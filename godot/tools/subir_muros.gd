## Muros e muretas mais altos (roda no computador, não vai no jogo). Pedido: quem está agachado atrás de um muro não
## pode levar tiro. Os muros de rua/quintal e os parapeitos das lajes tinham 0,85 a 1,48 m acima do chão; agachado,
## a cabeça (caixa de acerto até ~1,45 m) ficava de fora. Cada muro sobe até ALVO acima do chão mais alto encostado
## nele, contando a calçada baixa (até 25 cm) onde fica quem agacha encostado: a caixa de colisão e o desenho juntos
## (topo e tampa sobem, as laterais esticam com a textura no mesmo tamanho, a sombra acompanha, os níveis de longe
## continuam os mesmos e a colisão desenhada dos prédios acompanha o topo). O pulo de obstáculo (player.gd,
## _try_vault) vai até 1,8 m, então continua dando para pular o muro dos dois lados.
## O que conta como muro: caixa de colisão de 18 a 32 cm de grossura, nada em cima até 12 m, chão dos dois lados pelo
## menos 40 cm abaixo do topo (ou queda: beirada de laje) e 0,85 a 1,48 m de altura do lado mais alto.
## Pedaços emendados no mesmo topo (debaixo de pérgola, já altos num trecho em declive) sobem juntos com o muro.
## Fica de fora: peitoril de janela (tem parede em cima e dos dois lados), sacada e grade finas, arrimo (chão alto de
## um lado), mureta de estádio e de cais.
## uso: godot --headless --path . -s res://tools/subir_muros.gd [-- só_conferir] [lista=<arquivo.json>]
extends SceneTree

const ALVO := 1.5            # altura nova acima do chão mais alto encostado no muro (m)
const H_MIN := 0.85          # muros mais baixos que isso ficam como estão
const H_MAX := 1.48          # já altos o bastante
const G_MIN := 0.18          # grossura do muro (m)
const G_MAX := 0.32
const LADO := 0.35           # distância da face do muro onde se mede o chão
const PERTO := [0.5, 0.65]   # mais longe da face: calçada/degrau baixo onde o agachado encostado fica (corpo 0,35 m)
const DEGRAU := 0.25         # só conta como chão do agachado se for até isso mais alto que o chão do pé do muro
const QUEDA := 5.0           # sem chão até essa distância abaixo do topo = queda (beirada de laje)
const LIVRE := 0.4           # o chão dos dois lados fica pelo menos isso abaixo do topo (senão é arrimo/degrau)
const CIMA_MIN := 0.95       # pedaço com algo em cima (pérgola) só sobe se tiver isso de folga
const MARGEM := 0.06         # a tampa do muro é um pouco mais larga que a caixa
const FAIXA := 0.10          # vértices até isso abaixo do topo do desenho sobem (tampa e topo do corpo)
const ACIMA := 1.2           # coisa em cima do muro até essa altura sobe junto (vaso, luminária); mais alta só encurta
const KEEP_FLAGS := (1 << 29) | (0xFFF << 13)     # atributos comprimidos + formatos dos canais extras (lod_tiles.gd)
const INF := 1e9

var conferir := false
var saida := ""
var blocos := {}             # chave -> Node3D
var passo := 0
var caixas := []             # todas as caixas de colisão: {k, cs, x0, x1, z0, z1, yb, T}
var grade := {}              # célula de 2 m -> índices em caixas
var medidas := {}            # índice da caixa -> chão dos lados e o que tem em cima (_candidatos)
var grupo_de := {}           # índice da caixa -> grupo (para a lista)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	conferir = args.has("só_conferir")
	for a in args:
		if String(a).begins_with("lista="):
			saida = String(a).substr(6)
	for k in JSON.parse_string(FileAccess.get_file_as_string("res://map/tiles.json")):
		var s: Node3D = load("res://map/tiles/t_%s.scn" % k).instantiate()
		root.add_child(s)
		blocos[String(k)] = s

func _physics_process(_dt: float) -> bool:
	passo += 1
	if passo < 4:
		return false
	_junta_caixas()
	var cand := _candidatos()
	medidas = cand
	var sobe := _escolhe(cand)
	_aplica(sobe)
	quit()
	return true

## todas as caixas de colisão dos blocos (para achar quem encosta em quem)
func _junta_caixas() -> void:
	for k in blocos:
		var body := (blocos[k] as Node).get_node_or_null("colisao")
		if body == null:
			continue
		for c in body.get_children():
			var cs := c as CollisionShape3D
			if cs == null or not (cs.shape is BoxShape3D):
				continue
			var sz: Vector3 = (cs.shape as BoxShape3D).size
			var p := cs.global_position
			var b := {"k": k, "cs": cs, "x0": p.x - sz.x * 0.5, "x1": p.x + sz.x * 0.5, "z0": p.z - sz.z * 0.5,
				"z1": p.z + sz.z * 0.5, "yb": p.y - sz.y * 0.5, "T": p.y + sz.y * 0.5, "sz": sz, "p": p,
				"reta": cs.global_transform.basis.is_equal_approx(Basis.IDENTITY)}
			var i := caixas.size()
			caixas.append(b)
			for cx in range(floori((float(b.x0) - 0.1) / 2.0), floori((float(b.x1) + 0.1) / 2.0) + 1):
				for cz in range(floori((float(b.z0) - 0.1) / 2.0), floori((float(b.z1) + 0.1) / 2.0) + 1):
					var key := Vector2i(cx, cz)
					if not grade.has(key):
						grade[key] = []
					grade[key].append(i)
	print("caixas de colisão: ", caixas.size())

## caixas que encostam em a (de lado, com folga de 4 cm, e na mesma faixa de altura)
func _encostam(ia: int) -> Array:
	var a: Dictionary = caixas[ia]
	var out := {}
	for cx in range(floori((float(a.x0) - 0.1) / 2.0), floori((float(a.x1) + 0.1) / 2.0) + 1):
		for cz in range(floori((float(a.z0) - 0.1) / 2.0), floori((float(a.z1) + 0.1) / 2.0) + 1):
			for ib in grade.get(Vector2i(cx, cz), []):
				if ib == ia or out.has(ib):
					continue
				var b: Dictionary = caixas[ib]
				if float(b.x0) <= float(a.x1) + 0.04 and float(a.x0) <= float(b.x1) + 0.04 \
						and float(b.z0) <= float(a.z1) + 0.04 and float(a.z0) <= float(b.z1) + 0.04 \
						and float(b.yb) < float(a.T) + 0.05 and float(b.T) > float(a.yb):
					out[ib] = true
	return out.keys()

## caixas finas com as medidas: chão dos dois lados, o que tem em cima
func _candidatos() -> Dictionary:
	var ss := root.get_world_3d().direct_space_state
	var out := {}
	for i in caixas.size():
		var b: Dictionary = caixas[i]
		var sz: Vector3 = b.sz
		var thin := minf(sz.x, sz.z)
		var lng := maxf(sz.x, sz.z)
		if not bool(b.reta) or thin < G_MIN or thin > G_MAX or lng < 0.25 or sz.y < 0.2:
			continue
		var cp: Vector3 = b.p
		var T: float = b.T
		var ax := Vector3(1, 0, 0) if sz.x >= sz.z else Vector3(0, 0, 1)
		var sd := Vector3(0, 0, 1) if sz.x >= sz.z else Vector3(1, 0, 0)
		var n := 1 if lng < 1.0 else ceili(lng / 2.0) + 1
		var hs := [INF, INF]     # topo - chão mais alto no pé do muro, de cada lado
		var hp := [INF, INF]     # o mesmo contando a calçada um pouco mais longe (onde fica quem agacha encostado)
		for j in n:
			var t := 0.5 if n == 1 else lerpf(0.06, 0.94, float(j) / float(n - 1))
			var p: Vector3 = cp + ax * (t - 0.5) * lng
			for lado in 2:
				var sg := -1.0 if lado == 0 else 1.0
				var q: Vector3 = p + sd * sg * (thin * 0.5 + LADO)
				var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, T + 0.4, q.z), Vector3(q.x, T - QUEDA, q.z)))
				if h.is_empty():
					continue
				var f0: float = T - (h.position as Vector3).y
				hs[lado] = minf(float(hs[lado]), f0)
				hp[lado] = minf(float(hp[lado]), f0)
				for dd in PERTO:
					var q2: Vector3 = p + sd * sg * (thin * 0.5 + float(dd))
					var h2 := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q2.x, T + 0.4, q2.z), Vector3(q2.x, T - QUEDA, q2.z)))
					if h2.is_empty():
						continue
					var f2: float = T - (h2.position as Vector3).y
					if f2 < f0 and f0 - f2 <= DEGRAU:
						hp[lado] = minf(float(hp[lado]), f2)
		var up := -1.0
		for t in [0.04, 0.5, 0.96]:
			var p2: Vector3 = cp + ax * (float(t) - 0.5) * lng
			var hu := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p2.x, T + 0.03, p2.z), Vector3(p2.x, T + 12.0, p2.z)))
			if not hu.is_empty():
				var d := (hu.position as Vector3).y - T
				if up < 0.0 or d < up:
					up = d
		out[i] = {"hA": hs[0], "hB": hs[1], "pA": hp[0], "pB": hp[1], "up": up, "ax": ax, "lng": lng}
	print("caixas finas medidas: ", out.size())
	return out

## lados de um muro: os dois com o chão bem abaixo do topo (ou queda), e pelo menos um com chão
func _lados_ok(m: Dictionary) -> bool:
	return float(m.hA) >= LIVRE and float(m.hB) >= LIVRE and (float(m.hA) < INF or float(m.hB) < INF)

func _hmin(m: Dictionary) -> float:
	return minf(float(m.hA), float(m.hB))

## altura do muro para quem agacha encostado nele (calçada baixa conta)
func _hagacha(m: Dictionary) -> float:
	return minf(float(m.pA), float(m.pB))

## peitoril de janela: caixa mais alta encostada nas duas pontas (os batentes)
func _entre_batentes(i: int, m: Dictionary) -> bool:
	var b: Dictionary = caixas[i]
	var ax: Vector3 = m.ax
	var c: Vector3 = b.p
	var meio := float(m.lng) * 0.5
	var pontas := [false, false]
	for j in _encostam(i):
		var o: Dictionary = caixas[j]
		if float(o.T) < float(b.T) + 0.5:
			continue
		var oc := (Vector3(float(o.x0) + float(o.x1), 0, float(o.z0) + float(o.z1)) * 0.5 - Vector3(c.x, 0, c.z)).dot(ax)
		var omeio := ((float(o.x1) - float(o.x0)) if ax.x > 0.5 else (float(o.z1) - float(o.z0))) * 0.5
		if oc - omeio <= -meio + 0.3:
			pontas[0] = true
		if oc + omeio >= meio - 0.3:
			pontas[1] = true
	return pontas[0] and pontas[1]

## quais sobem e quanto: muros soltos (sementes) e os pedaços emendados no mesmo topo; cada grupo sobe junto
func _escolhe(cand: Dictionary) -> Dictionary:
	var semente := {}
	for i in cand:
		var m: Dictionary = cand[i]
		var hm := _hmin(m)
		var ha := _hagacha(m)
		if float(m.up) < 0.0 and _lados_ok(m) and hm >= H_MIN and ha < H_MAX:
			semente[i] = ALVO - ha
	var feito := {}
	var sobe := {}               # índice da caixa -> quanto sobe
	var grupos := 0
	var extra := 0
	for s in semente:
		if feito.has(s):
			continue
		var fila := [s]
		var membros := []
		feito[s] = true
		var d := 0.0
		while not fila.is_empty():
			var i: int = fila.pop_back()
			membros.append(i)
			if semente.has(i):
				d = maxf(d, float(semente[i]))
			for j in _encostam(i):
				if feito.has(j) or not cand.has(j):
					continue
				if absf(float(caixas[j].T) - float(caixas[i].T)) > 0.02:
					continue
				var m: Dictionary = cand[j]
				if not semente.has(j):
					if not _lados_ok(m) or _hmin(m) < LIVRE:
						continue
					if float(m.up) >= 0.0 and (float(m.up) < CIMA_MIN or _entre_batentes(j, m)):
						continue
				feito[j] = true
				fila.append(j)
		grupos += 1
		for i in membros:
			sobe[i] = d
			grupo_de[i] = grupos
			if not semente.has(i):
				extra += 1
	print("muros que sobem: ", sobe.size(), " (", semente.size(), " soltos + ", extra, " emendados) em ", grupos, " grupos")
	return sobe

## sobe a colisão e o desenho. O desenho de um muro na divisa pode estar na malha do bloco vizinho: as passadas
## olham todas as malhas de todos os blocos contra a lista inteira de muros. A malha é vista em peças (triângulos
## ligados): peça toda dentro dos muros que sobem (corpo, tampa, fachada até o topo) sobe; peça que sai para fora
## (muro encostado que fica, telhado) fica parada, sem virar rampa. Se a parte de cima do próprio muro está numa
## peça que fica (tampa comprida que segue para um trecho que não sobe), o muro não sobe: desenho e colisão juntos
func _aplica(sobe: Dictionary) -> void:
	var ws := []                 # {i, k, x0, x1, z0, z1, T, d, vt, c, ax, meio, meia, ...}
	var wg := {}                 # célula de 1 m -> índices em ws (com a margem)
	for i in sobe:
		var b: Dictionary = caixas[i]
		var sz: Vector3 = b.sz
		var wi := ws.size()
		ws.append({"i": i, "k": b.k, "x0": b.x0, "x1": b.x1, "z0": b.z0, "z1": b.z1, "T": b.T, "d": sobe[i], "vt": -INF,
			"nv": 0, "torto": 0, "c": b.p, "ax": Vector3(1, 0, 0) if sz.x >= sz.z else Vector3(0, 0, 1),
			"meio": maxf(sz.x, sz.z) * 0.5, "meia": minf(sz.x, sz.z) * 0.5})
		for cx in range(floori(float(b.x0) - MARGEM), floori(float(b.x1) + MARGEM) + 1):
			for cz in range(floori(float(b.z0) - MARGEM), floori(float(b.z1) + MARGEM) + 1):
				var key := Vector2i(cx, cz)
				if not wg.has(key):
					wg[key] = []
				wg[key].append(wi)
	var mis := []
	for k in blocos:
		for mi in (blocos[k] as Node).find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).mesh is ArrayMesh and String(mi.name) != "terreno":
				mis.append([k, mi])
	# 1) topo do desenho de cada muro (com a margem: a tampa é mais larga que a caixa; sem as malhas só de sombra)
	for e in mis:
		var mi: MeshInstance3D = e[1]
		if String(mi.name).begins_with("sombra"):
			continue
		var xf := mi.global_transform
		var am: ArrayMesh = mi.mesh
		for si in am.get_surface_count():
			var V: PackedVector3Array = am.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for vi in V.size():
				var p := xf * V[vi]
				for wi in _donos(p, ws, wg):
					var w: Dictionary = ws[wi]
					if p.y >= float(w.T) - 0.2 and p.y <= float(w.T) + 0.15 and p.y > float(w.vt):
						w.vt = p.y
	var dif := {}
	var sem := 0
	for w in ws:
		if float(w.vt) < float(w.T) - 0.06:
			sem += 1
			w.d = 0.0                 # sem desenho no topo da caixa (colisão invisível): não mexe
		else:
			var dd := snappedf(float(w.vt) - float(w.T), 0.01)
			dif[dd] = int(dif.get(dd, 0)) + 1
	print("topo do desenho - topo da caixa (m): ", dif, "  sem desenho no topo: ", sem)
	# 2) vértices perto dos muros e os triângulos deles, por superfície (todas as malhas, a sombra também)
	var sup := []
	for e in mis:
		var mi: MeshInstance3D = e[1]
		var xf := mi.global_transform
		var am: ArrayMesh = mi.mesh
		for si in am.get_surface_count():
			var a := am.surface_get_arrays(si)
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var W := {}
			for vi in V.size():
				var p := xf * V[vi]
				if not _donos(p, ws, wg).is_empty():
					W[vi] = p
			if W.is_empty():
				continue
			var I = a[Mesh.ARRAY_INDEX]
			var n: int = (I as PackedInt32Array).size() if I != null else V.size()
			var tris := PackedInt32Array()
			for t in range(0, n - 2, 3):
				var i0: int = I[t] if I != null else t
				var i1: int = I[t + 1] if I != null else t + 1
				var i2: int = I[t + 2] if I != null else t + 2
				if W.has(i0) or W.has(i1) or W.has(i2):
					tris.append(i0)
					tris.append(i1)
					tris.append(i2)
			sup.append({"mi": mi, "k": e[0], "si": si, "a": a, "W": W, "tris": tris, "xf": xf, "mov": {}})
	# 3) quais peças sobem; muro com a própria parte de cima presa sai da lista (de novo até não mudar nada)
	var rodadas := 0
	var barrados := 0
	while true:
		var bloq := {}
		for s in sup:
			_pecas(s, ws, wg, bloq)
		rodadas += 1
		if bloq.is_empty():
			break
		for wi in bloq:
			ws[wi].d = 0.0
		barrados += bloq.size()
	print("rodadas: ", rodadas, "  muros que ficaram (parte de cima presa a outra coisa): ", barrados)
	# 4) vértices sobem; a face que estica (topo sobe, pé fica) ganha textura no mesmo tamanho; a peça que sobe
	# inteira (tampa) leva a textura junto. O par é o vértice de baixo que fica parado, na mesma linha e normal
	var malhas := {}             # MeshInstance3D -> [k, arrays das superfícies]
	var nvt := 0
	for s in sup:
		var mov: Dictionary = s.mov
		if mov.is_empty():
			continue
		var mi: MeshInstance3D = s.mi
		if not malhas.has(mi):
			var todas := []
			for si in (mi.mesh as ArrayMesh).get_surface_count():
				todas.append(null)
			malhas[mi] = [s.k, todas]
		var a: Array = s.a
		var W: Dictionary = s.W
		var xf: Transform3D = s.xf
		var inv := xf.affine_inverse()
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var N = a[Mesh.ARRAY_NORMAL]
		var UV = a[Mesh.ARRAY_TEX_UV]
		var sombra := String(mi.name).begins_with("sombra")
		if UV != null and N != null:
			var pares := {}
			for vi in W:
				if mov.has(vi):
					continue
				var key := _chave(W[vi], N[vi])
				if not pares.has(key):
					pares[key] = []
				pares[key].append(vi)
			for vi in mov:
				var p: Vector3 = W[vi]
				var melhor := -1
				var ymin := p.y - 0.02
				for vj in pares.get(_chave(p, N[vi]), []):
					var py: float = (W[vj] as Vector3).y
					if py < ymin:
						ymin = py
						melhor = vj
				if melhor >= 0:
					var g: Vector2 = (UV[vi] - UV[melhor]) / (p.y - ymin)
					UV[vi] = UV[vi] + g * float(mov[vi])
			a[Mesh.ARRAY_TEX_UV] = UV
		# face torta: triângulo deitado com um vértice que sobe e outro parado vira rampa (só conta)
		if not sombra:
			var tris: PackedInt32Array = s.tris
			for t in range(0, tris.size(), 3):
				var n_sobe := int(mov.has(tris[t])) + int(mov.has(tris[t + 1])) + int(mov.has(tris[t + 2]))
				if n_sobe == 0 or n_sobe == 3:
					continue
				var p0 := xf * V[tris[t]]
				var nf := (xf * V[tris[t + 1]] - p0).cross(xf * V[tris[t + 2]] - p0)
				if nf.length() < 1e-6 or absf(nf.normalized().y) < 0.2:
					continue
				for va in [tris[t], tris[t + 1], tris[t + 2]]:
					if mov.has(va):
						for wi in _donos(W[va], ws, wg):
							var wt: Dictionary = ws[wi]
							wt.torto = int(wt.torto) + 1
							if not wt.has("tp"):
								var q: Vector3 = W[va]
								wt.tp = [snappedf(q.x, 0.01), snappedf(q.y, 0.01), snappedf(q.z, 0.01)]
			for vi in mov:
				for wi in _donos(W[vi], ws, wg):
					ws[wi].nv = int(ws[wi].nv) + 1
		for vi in mov:
			V[vi] = inv * ((W[vi] as Vector3) + Vector3(0, float(mov[vi]), 0))
		a[Mesh.ARRAY_VERTEX] = V
		nvt += mov.size()
		malhas[mi][1][int(s.si)] = a
	var mexidos := {}            # blocos que mudaram
	for mi in malhas:
		var am: ArrayMesh = (mi as MeshInstance3D).mesh
		var surf: Array = malhas[mi][1]
		for si in surf.size():
			if surf[si] == null:
				surf[si] = am.surface_get_arrays(si)
		(mi as MeshInstance3D).mesh = _refaz(am, surf)
		mexidos[malhas[mi][0]] = true
	# 5) caixas de colisão
	var lista := []
	var nmuros := 0
	var poucos := 0
	var tortos := 0
	for w in ws:
		if float(w.d) <= 0.0:
			continue
		if int(w.nv) < 8:
			poucos += 1
		if int(w.torto) > 0:
			tortos += 1
		var b: Dictionary = caixas[int(w.i)]
		var cs: CollisionShape3D = b.cs
		var bs := (cs.shape as BoxShape3D).duplicate() as BoxShape3D
		bs.size.y += float(w.d)
		cs.shape = bs
		cs.position.y += float(w.d) * 0.5
		mexidos[w.k] = true
		nmuros += 1
		lista.append({"k": w.k, "c": [snappedf(cs.global_position.x, 0.01), snappedf(cs.global_position.y, 0.01), snappedf(cs.global_position.z, 0.01)],
			"s": [snappedf(bs.size.x, 0.01), snappedf(bs.size.y, 0.01), snappedf(bs.size.z, 0.01)],
			"T": snappedf(float(w.T) + float(w.d), 0.001), "d": snappedf(float(w.d), 0.001), "vt": snappedf(float(w.vt), 0.001), "nv": w.nv,
			"hA": snappedf(minf(float(medidas[int(w.i)].hA), 99.0), 0.001), "hB": snappedf(minf(float(medidas[int(w.i)].hB), 99.0), 0.001),
			"pA": snappedf(minf(float(medidas[int(w.i)].pA), 99.0), 0.001), "pB": snappedf(minf(float(medidas[int(w.i)].pB), 99.0), 0.001),
			"up": snappedf(float(medidas[int(w.i)].up), 0.01), "g": grupo_de[int(w.i)], "torto": w.torto, "tp": w.get("tp", [])})
	# 6) colisão desenhada dos prédios (predios_col/pisos_col, malha de triângulos simplificada): o topo antigo do muro
	# ficava dentro da caixa nova e atrapalhava o pulo (o raio que mede o topo começa dentro da caixa e acha o topo
	# velho). Triângulo todo dentro dos muros que sobem: os vértices da faixa do topo sobem junto
	var ntri_col := 0
	var nvt_col := 0
	for k in blocos:
		for n in (blocos[k] as Node).find_children("*", "CollisionShape3D", true, false):
			var ccs := n as CollisionShape3D
			if not (ccs.shape is ConcavePolygonShape3D):
				continue
			var cxf := ccs.global_transform
			var cinv := cxf.affine_inverse()
			var F: PackedVector3Array = (ccs.shape as ConcavePolygonShape3D).get_faces()
			var mudou := false
			for t in range(0, F.size() - 2, 3):
				var tp := [cxf * F[t], cxf * F[t + 1], cxf * F[t + 2]]
				var dn := []
				for q in tp:
					var o := _donos(q, ws, wg)
					if o.is_empty():
						break
					dn.append(o)
				if dn.size() < 3:
					continue
				var sobe_t := false
				for j in 3:
					var q: Vector3 = tp[j]
					var dd := 0.0
					for wi in dn[j]:
						var w: Dictionary = ws[wi]
						if q.y >= minf(float(w.vt), float(w.T)) - FAIXA and q.y <= float(w.vt) + 0.005:
							dd = maxf(dd, float(w.d))
					if dd > 0.0:
						F[t + j] = cinv * (q + Vector3(0, dd, 0))
						nvt_col += 1
						sobe_t = true
				if sobe_t:
					ntri_col += 1
					mudou = true
			if mudou:
				var sh := (ccs.shape as ConcavePolygonShape3D).duplicate() as ConcavePolygonShape3D
				sh.set_faces(F)
				ccs.shape = sh
				mexidos[k] = true
	print("colisão desenhada dos prédios: %d triângulos e %d vértices subiram" % [ntri_col, nvt_col])
	print("muros subidos: %d  vértices: %d  malhas refeitas: %d  blocos: %d  muros com menos de 8 vértices no topo: %d  com face torta: %d" % [
		nmuros, nvt, malhas.size(), mexidos.size(), poucos, tortos])
	if not conferir:
		for k in mexidos:
			var ps := PackedScene.new()
			ps.pack(blocos[k])
			var er := ResourceSaver.save(ps, "res://map/tiles/t_%s.scn" % k, ResourceSaver.FLAG_COMPRESS)
			if er != OK:
				push_error("falhou ao salvar o bloco %s: %d" % [k, er])
	_confere_coisas(lista)
	if saida != "":
		var f := FileAccess.open(saida, FileAccess.WRITE)
		f.store_string(JSON.stringify(lista))
		f.close()

## muros que sobem (d > 0) com o ponto dentro da caixa mais a margem da tampa, de lado
func _donos(p: Vector3, ws: Array, wg: Dictionary) -> Array:
	var out := []
	for wi in wg.get(Vector2i(floori(p.x), floori(p.z)), []):
		var w: Dictionary = ws[wi]
		if float(w.d) > 0.0 and p.x >= float(w.x0) - MARGEM and p.x <= float(w.x1) + MARGEM \
				and p.z >= float(w.z0) - MARGEM and p.z <= float(w.z1) + MARGEM:
			out.append(wi)
	return out

## peças (triângulos ligados) de uma superfície: quais vértices sobem e quanto; muros com a parte de cima presa
func _pecas(s: Dictionary, ws: Array, wg: Dictionary, bloq: Dictionary) -> void:
	var W: Dictionary = s.W
	var cur := {}                # vértice -> muros que sobem com ele dentro
	for vi in W:
		var dn := _donos(W[vi], ws, wg)
		if not dn.is_empty():
			cur[vi] = dn
	var mov := {}
	s.mov = mov
	if cur.is_empty():
		return
	var pai := {}
	var tris: PackedInt32Array = s.tris
	for t in range(0, tris.size(), 3):
		if cur.has(tris[t]) or cur.has(tris[t + 1]) or cur.has(tris[t + 2]):
			_une(pai, tris[t], tris[t + 1])
			_une(pai, tris[t], tris[t + 2])
	var pecas := {}
	for v in pai:
		var r := _raiz(pai, v)
		if not pecas.has(r):
			pecas[r] = []
		pecas[r].append(v)
	for r in pecas:
		var mem: Array = pecas[r]
		var dentro := true
		var na_faixa := false
		var alto := false
		for v in mem:
			if not cur.has(v):
				dentro = false
				continue
			var y: float = (W[v] as Vector3).y
			for wi in cur[v]:
				var w: Dictionary = ws[wi]
				if y >= minf(float(w.vt), float(w.T)) - FAIXA and y <= float(w.vt) + 0.005:
					na_faixa = true
				elif y > float(w.vt) + ACIMA:
					alto = true
		if not na_faixa:
			continue
		if dentro:
			# peça toda nos muros: a faixa do topo sobe; coisa baixa em cima do muro sobe inteira; poste alto em
			# cima do muro (pérgola) só encurta embaixo
			for v in mem:
				var y: float = (W[v] as Vector3).y
				var d := 0.0
				for wi in cur[v]:
					var w: Dictionary = ws[wi]
					var lo := minf(float(w.vt), float(w.T)) - FAIXA
					var hi := float(w.vt) + 0.005
					if y >= lo and (y <= hi or (not alto and y <= hi + ACIMA)):
						d = maxf(d, float(w.d))
				if d > 0.0:
					mov[v] = d
			continue
		# peça presa a outra coisa fica. Se ela é a parte de cima do próprio muro (cobre mais da metade do
		# comprimento dele, na grossura dele), o muro não sobe
		for wi in _muros_presos(mem, cur, ws, W):
			bloq[wi] = true

## muros cuja parte de cima está nesta peça que não pode subir
func _muros_presos(mem: Array, cur: Dictionary, ws: Array, W: Dictionary) -> Array:
	var faixa := {}              # muro -> [menor, maior] posição ao longo do muro dos vértices da peça no topo dele
	for v in mem:
		if not cur.has(v):
			continue
		var p: Vector3 = W[v]
		for wi in cur[v]:
			var w: Dictionary = ws[wi]
			if p.y < minf(float(w.vt), float(w.T)) - FAIXA or p.y > float(w.vt) + 0.005:
				continue
			var ax: Vector3 = w.ax
			var o: Vector3 = p - (w.c as Vector3)
			if absf(o.dot(Vector3(ax.z, 0, ax.x))) > float(w.meia) + 0.045:
				continue
			var t := clampf(o.dot(ax), -float(w.meio), float(w.meio))
			if not faixa.has(wi):
				faixa[wi] = [t, t]
			else:
				faixa[wi] = [minf(faixa[wi][0], t), maxf(faixa[wi][1], t)]
	var out := []
	for wi in faixa:
		if float(faixa[wi][1]) - float(faixa[wi][0]) > 1.2 * float(ws[wi].meio):
			out.append(wi)
	return out

func _raiz(pai: Dictionary, v: int) -> int:
	var r := v
	while int(pai[r]) != r:
		r = pai[r]
	var c := v
	while int(pai[c]) != r:
		var nx: int = pai[c]
		pai[c] = r
		c = nx
	return r

func _une(pai: Dictionary, a: int, b: int) -> void:
	if not pai.has(a):
		pai[a] = a
	if not pai.has(b):
		pai[b] = b
	var ra := _raiz(pai, a)
	var rb := _raiz(pai, b)
	if ra != rb:
		pai[ra] = rb

## par de baixo da mesma face: mesmo x/z (2 mm) e mesma normal
func _chave(p: Vector3, n: Vector3) -> Vector4i:
	return Vector4i(roundi(p.x * 500.0), roundi(p.z * 500.0), roundi(n.x * 20.0) * 64 + roundi(n.z * 20.0), roundi(n.y * 20.0))

## malha de novo com as mesmas superfícies, materiais, formatos e níveis de longe (os índices dos níveis não mudam:
## os vértices são os mesmos, só mais altos)
func _refaz(am: ArrayMesh, surf: Array) -> ArrayMesh:
	var nm := ArrayMesh.new()
	for si in am.get_surface_count():
		var d := RenderingServer.mesh_get_surface(am.get_rid(), si)
		var ni := int(d.get("index_count", 0))
		var ib: PackedByteArray = d.get("index_data", PackedByteArray())
		var passo_i := ib.size() / ni if ni > 0 else 2
		var lods := {}
		for l in d.get("lods", []):
			var raw: PackedByteArray = l.index_data
			var idx := PackedInt32Array()
			if passo_i == 4:
				idx = raw.to_int32_array()
			else:
				idx.resize(raw.size() / 2)
				for q in idx.size():
					idx[q] = raw.decode_u16(q * 2)
			lods[float(l.edge_length)] = idx
		nm.add_surface_from_arrays(am.surface_get_primitive_type(si), surf[si], [], lods, am.surface_get_format(si) & KEEP_FLAGS)
		nm.surface_set_material(si, am.surface_get_material(si))
		nm.surface_set_name(si, am.surface_get_name(si))
	nm.custom_aabb = am.custom_aabb
	nm.resource_name = am.resource_name
	return nm

## loot, portas, vidros e escadas de mão que ficariam dentro de um muro que subiu (só aviso)
func _confere_coisas(lista: Array) -> void:
	var dentro := func(x: float, y: float, z: float) -> bool:
		for w in lista:
			var c: Array = w.c
			var s: Array = w.s
			if absf(x - float(c[0])) <= float(s[0]) * 0.5 + 0.1 and absf(z - float(c[2])) <= float(s[2]) * 0.5 + 0.1 \
					and y >= float(w.T) - float(w.d) - 0.3 and y <= float(w.T) + 0.2:
				return true
		return false
	var lr: Resource = load("res://map/loot.res")
	var pts: PackedFloat32Array = lr.get_meta("pts", PackedFloat32Array())
	var nl := 0
	for i in range(0, pts.size(), 3):
		if dentro.call(pts[i], pts[i + 1], pts[i + 2]):
			nl += 1
			print("  aviso: loot em cima de muro que subiu: (%.1f, %.2f, %.1f)" % [pts[i], pts[i + 1], pts[i + 2]])
	var dr: Resource = load("res://map/doors.res")
	var da: PackedFloat32Array = dr.get_meta("d", PackedFloat32Array())
	var dk: int = int(dr.get_meta("n", 6))
	var nd := 0
	for i in range(0, da.size(), dk):
		if dentro.call(da[i], da[i + 2] + 0.5, da[i + 1]):
			nd += 1
			print("  aviso: porta encostada em muro que subiu: (%.1f, %.2f, %.1f)" % [da[i], da[i + 2], da[i + 1]])
	print("loot em cima de muro: ", nl, "  portas encostadas: ", nd)
