## Monta os modelos dos veículos para a partida a partir dos .glb:
##  - BUGGY (modelo enviado pelo dono do jogo, já convertido): as 4 rodas vêm separadas e centradas no
##    próprio eixo (giram de verdade e esterçam). Medidas em metros, frente em +Z, chão no y = 0.
##  - HELICÓPTERO (modelo enviado pelo dono do jogo, já convertido: 13,5 m, nariz em +Z, esquis no y = 0):
##    rotor principal e rotor de cauda carenado com pivô no eixo de verdade (encontrado medindo as pontas
##    das pás).
## As malhas das rodas/volante/rotores são calculadas uma vez e reaproveitadas em todos os veículos.
extends RefCounted

const BUGGY := "res://assets/vehicles/buggy.glb"
const VEH_SKIN := preload("res://scripts/veh_skin.gd")
const HELI := "res://assets/vehicles/helicopter.glb"
## moto (modelo enviado pelo dono do jogo, convertido por tools/build_moto.gd: 2,1 m, frente em +Z, pneus no
## y = 0): corpo e as duas rodas separadas com a origem no eixo
const MOTO_BODY := "res://assets/vehicles/moto_body.res"
const MOTO_WF := "res://assets/vehicles/moto_rf.res"
const MOTO_WR := "res://assets/vehicles/moto_rt.res"
const MOTO_HUBS := [Vector3(0, 0.322, 0.7634), Vector3(0, 0.3239, -0.7634)]   # dianteira, traseira
const MOTO_R := [0.322, 0.313]
const MOTO_STEER := "res://assets/vehicles/moto_steer.res"      # garfo, farol e guidão (tools/split_moto_steer.gd)
const MOTO_STEER_P := Vector3(0, 0.9, 0.451)                       # ponto no eixo da direção
const MOTO_STEER_A := Vector3(0, 0.8988, -0.4386)                  # eixo da direção (inclinado ~26 graus)
const HELI_HIDE := []
const HELI_SCALE := 1.0
## malhas com níveis de longe (LOD) feitas por tools/veiculos_lod.gd ("<modelo>_<peça>.res"): entram no lugar das
## do .glb na montagem (moto e ultraleve já vêm assim nos .res deles)
const LOD_DIR := "res://assets/vehicles/lod/"

static var _wheels := []          # [{c, r, parts: [Mesh], names: [nome de cada peça]}] (frente esq, frente dir, trás esq, trás dir)
## raio do aro (a roda do buggy sem o pneu: o corte de tools/veiculos_lod.gd)
const ARO_R := 0.245
static var _heli := {}            # {rotor_c, tail_c, lift}

## malha de uma peça já levada para o espaço do carro (pontos, normais, uv e índices)
static func _arrays(mi: MeshInstance3D, xf: Transform3D) -> Dictionary:
	var a: Array = mi.mesh.surface_get_arrays(0)
	var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N = a[Mesh.ARRAY_NORMAL]
	var out_p := PackedVector3Array()
	out_p.resize(P.size())
	var out_n := PackedVector3Array()
	var nb := xf.basis.inverse().transposed()
	for i in P.size():
		out_p[i] = xf * P[i]
	if N is PackedVector3Array and (N as PackedVector3Array).size() == P.size():
		out_n.resize(P.size())
		for i in P.size():
			out_n[i] = (nb * (N as PackedVector3Array)[i]).normalized()
	var idx = a[Mesh.ARRAY_INDEX]
	if not (idx is PackedInt32Array) or (idx as PackedInt32Array).is_empty():
		idx = PackedInt32Array(range(P.size()))
	return {"p": out_p, "n": out_n, "uv": a[Mesh.ARRAY_TEX_UV], "i": idx, "mat": mi.mesh.surface_get_material(0)}

static func _hub(P: PackedVector3Array, u: int, v: int) -> Vector2:
	var c0 := Vector2.ZERO
	for p in P:
		c0 += Vector2(p[u], p[v])
	c0 /= maxf(1.0, P.size())
	var rmax := 0.0
	for p in P:
		rmax = maxf(rmax, Vector2(p[u], p[v]).distance_to(c0))
	# pontas: os pontos mais longe do centro aproximado
	var sx := 0.0; var sy := 0.0; var sxx := 0.0; var syy := 0.0; var sxy := 0.0; var sz := 0.0; var szx := 0.0; var szy := 0.0; var n := 0.0
	for p in P:
		var q := Vector2(p[u], p[v])
		if q.distance_to(c0) < rmax * 0.8:
			continue
		var z := q.x * q.x + q.y * q.y
		sx += q.x; sy += q.y; sxx += q.x * q.x; syy += q.y * q.y; sxy += q.x * q.y
		sz += z; szx += z * q.x; szy += z * q.y; n += 1.0
	if n < 3.0:
		return c0
	# Kasa: x²+y² = a x + b y + c
	var M := [[sxx, sxy, sx], [sxy, syy, sy], [sx, sy, n]]
	var r := [szx, szy, sz]
	var s := _solve3(M, r)
	return Vector2(s[0] * 0.5, s[1] * 0.5)

static func _solve3(M: Array, r: Array) -> Array:
	var a: Array = [M[0].duplicate(), M[1].duplicate(), M[2].duplicate()]
	var b: Array = r.duplicate()
	for i in 3:
		var piv: int = i
		for k in range(i + 1, 3):
			if absf(a[k][i]) > absf(a[piv][i]):
				piv = k
		var t = a[i]; a[i] = a[piv]; a[piv] = t
		var tb = b[i]; b[i] = b[piv]; b[piv] = tb
		if absf(a[i][i]) < 1e-12:
			return [0.0, 0.0, 0.0]
		for k in range(i + 1, 3):
			var f: float = a[k][i] / a[i][i]
			for j in range(i, 3):
				a[k][j] -= f * a[i][j]
			b[k] -= f * b[i]
	var x := [0.0, 0.0, 0.0]
	for i in range(2, -1, -1):
		var s: float = b[i]
		for j in range(i + 1, 3):
			s -= a[i][j] * x[j]
		x[i] = s / a[i][i]
	return x

## buggy (modelo enviado pelo dono do jogo, já convertido: 3,9 m, nariz em +Z, pneus no y = 0): as 4 rodas
## vêm em peças separadas (roda_fe, roda_fd, roda_te, roda_td), cada uma com a origem no centro do eixo. Cada roda
## vira duas peças, o aro e o pneu (assets/vehicles/lod/buggy_aro_*.res e buggy_pneu_*.res): o tiro fura o pneu
## e ele some (buggy.gd)
static func _prep_buggy() -> void:
	if not _wheels.is_empty():
		return
	var g: Node3D = (load(BUGGY) as PackedScene).instantiate()
	for nm in ["roda_fe", "roda_fd", "roda_te", "roda_td"]:
		var mi: MeshInstance3D = g.find_child(nm, true, false)
		if mi == null:
			continue
		var r := mi.mesh.get_aabb().size.y * 0.5
		var pa := LOD_DIR + "buggy_aro_%s.res" % nm.substr(5)
		var pp := LOD_DIR + "buggy_pneu_%s.res" % nm.substr(5)
		if ResourceLoader.exists(pa) and ResourceLoader.exists(pp):
			_wheels.append({"c": mi.position, "r": r, "parts": [load(pa), load(pp)], "names": ["aro", "pneu"]})
		else:
			_wheels.append({"c": mi.position, "r": r, "parts": [_lod_mesh("buggy", nm, mi.mesh)], "names": ["roda"]})
	g.free()

## malha da peça com os níveis de longe, se existir
static func _lod_mesh(modelo: String, peca: String, orig: Mesh) -> Mesh:
	var p := LOD_DIR + "%s_%s.res" % [modelo, peca]
	return load(p) as Mesh if ResourceLoader.exists(p) else orig

static func _lod(root: Node, modelo: String, pecas: Array) -> void:
	for nm in pecas:
		var mi := root.find_child(nm, true, false) as MeshInstance3D
		if mi:
			mi.mesh = _lod_mesh(modelo, nm, mi.mesh)

## buggy: {"body": Node3D (lataria), "wheels": [{c, r, node}], "steer": Node3D (pivô do volante)}
static func buggy() -> Dictionary:
	_prep_buggy()
	var body := Node3D.new()
	var g: Node3D = (load(BUGGY) as PackedScene).instantiate()
	body.add_child(g)
	for nm in ["roda_fe", "roda_fd", "roda_te", "roda_td"]:
		var n := g.find_child(nm, true, false)
		if n:
			n.free()
	_lod(g, "buggy", ["corpo"])
	body.set_meta("skin_g", g)          # pintura original; a skin entra quando o dono dirige (vehicles.gd)
	var W := []
	for w in _wheels:
		var wn := Node3D.new()
		for k in (w.parts as Array).size():
			var mi := MeshInstance3D.new()
			mi.mesh = w.parts[k]
			mi.name = String(w.names[k])
			wn.add_child(mi)
		W.append({"c": w.c, "r": w.r, "node": wn})
	g.set_meta("skin_rodas", W.map(func(w): return w.node))     # a skin do carro também pinta as rodas (veh_skin.gd)
	return {"body": body, "wheels": W, "steer": null}

## moto: {"body": Node3D (corpo), "wheels": [{c, r, node}] (dianteira, traseira; giram em X)}
static func moto() -> Dictionary:
	var body := Node3D.new()
	var mb := MeshInstance3D.new()
	mb.mesh = load(MOTO_BODY)
	body.add_child(mb)
	var W := []
	for i in 2:
		var wn := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = load(MOTO_WF if i == 0 else MOTO_WR)
		wn.add_child(mi)
		W.append({"c": MOTO_HUBS[i], "r": MOTO_R[i], "node": wn})
	# a frente que vira com o guidão (gira em volta do eixo da direção)
	var st := Node3D.new()
	st.position = MOTO_STEER_P
	if ResourceLoader.exists(MOTO_STEER):
		var ms := MeshInstance3D.new()
		ms.mesh = load(MOTO_STEER)
		st.add_child(ms)
	body.add_child(st)
	return {"body": body, "wheels": W, "steer": st}

## helicóptero: {"body": Node3D, "rotor": Node3D (gira em Y), "tail": Node3D (gira em X), "rotor_r": raio das pás}
static func heli() -> Dictionary:
	var body := Node3D.new()
	var g: Node3D = (load(HELI) as PackedScene).instantiate()
	g.scale = Vector3.ONE * HELI_SCALE
	body.add_child(g)
	body.set_meta("skin_g", g)
	for nm in HELI_HIDE:
		var n := g.find_child(nm, true, false)
		if n:
			n.free()
	var lo := 1e9
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (mi as Node3D).transform * (mi as MeshInstance3D).mesh.get_aabb()
		lo = minf(lo, bb.position.y)
	g.position.y = -lo * HELI_SCALE
	var out := {"body": body}
	for k in [["main_rotor", 0, 2, "rotor"], ["back_fan", 1, 2, "tail"]]:
		var mi: MeshInstance3D = g.find_child(k[0], true, false)
		if mi == null:
			out[k[3]] = Node3D.new()
			continue
		var A := _arrays(mi, mi.transform)
		var hub := _hub(A.p, k[1], k[2])
		var c := Vector3.ZERO
		var bb := mi.transform * mi.mesh.get_aabb()
		c = bb.get_center()
		if k[3] == "rotor":
			c.x = hub.x
			c.z = hub.y
			out["rotor_r"] = maxf(bb.size.x, bb.size.z) * 0.5 * HELI_SCALE
		else:
			c.y = hub.x
			c.z = hub.y
		var piv := Node3D.new()
		piv.position = c
		g.add_child(piv)
		mi.get_parent().remove_child(mi)
		mi.owner = null                    # sai da cena do .glb (sem isso o Godot avisa que o dono fica inconsistente)
		piv.add_child(mi)
		mi.transform = Transform3D(mi.transform.basis, mi.transform.origin - c)
		out[k[3]] = piv
	_lod(g, "helicopter", ["corpo", "main_rotor", "back_fan"])     # depois dos eixos (medidos na malha original)
	return out

## ULTRALEVE (planador a motor: modelo enviado pelo dono do jogo, convertido por tools/build_glider.gd:
## nariz em +Z, pneus no y = 0). A malha vem em escala 4 e entra aqui com GLIDER_K (6,2 m de asa, 3,1 m de
## altura: cabem os dois bancos em fila). As pás da hélice (atrás, dentro da gaiola) giram em Z no eixo dela.
const GLIDER_BODY := "res://assets/vehicles/glider_body.res"
const GLIDER_PROP := "res://assets/vehicles/glider_prop.res"
const GLIDER_K := 0.82
const GLIDER_HUB := Vector3(0.0017, 1.9443, -2.5139)     # eixo da hélice na malha (escala 4)
## centro de giro da hélice (7 pás) dentro da malha dela: medido pela simetria das pás (o meio da caixa ficava
## ~6 cm fora e a hélice girava ovalada)
const GLIDER_PROP_C := Vector3(0.022, 0.058, 0.0)
const GLIDER_PROP_N := Vector3(0.00116, -0.01383, 0.9999)   # disco das pás um pouco inclinado: endireita

## ultraleve: {"body": Node3D, "prop": Node3D (gira em Z), "prop_c": centro da hélice, "prop_r": raio}
static func glider() -> Dictionary:
	var body := Node3D.new()
	var g := Node3D.new()
	g.scale = Vector3.ONE * GLIDER_K
	body.add_child(g)
	var mb := MeshInstance3D.new()
	mb.mesh = load(GLIDER_BODY)
	g.add_child(mb)
	body.set_meta("skin_g", g)          # corpo e hélice: a skin entra quando o dono pilota (vehicles.gd)
	var piv := Node3D.new()
	piv.position = GLIDER_HUB + GLIDER_PROP_C
	g.add_child(piv)
	var mp := MeshInstance3D.new()
	mp.mesh = load(GLIDER_PROP)
	mp.basis = Basis(Quaternion(GLIDER_PROP_N.normalized(), Vector3(0, 0, 1)))
	mp.position = -(mp.basis * GLIDER_PROP_C)
	piv.add_child(mp)
	return {"body": body, "prop": piv, "prop_c": (GLIDER_HUB + GLIDER_PROP_C) * GLIDER_K, "prop_r": 0.94 * GLIDER_K}
