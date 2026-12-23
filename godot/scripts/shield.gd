## ESCUDO DE CAMPO (só no Battle Royale clássico e ranqueado: às vezes aparece nas lojinhas do mapa; cada jogador
## carrega um só, pesado na mochila).
## Escolhido no seletor das granadas; tocar em atirar monta o escudo no chão, na frente do jogador: a câmera vai
## para a 1ª pessoa e o escudo abre em etapas (1,5 s), como o da versão antiga:
##  1) sobe a placa do meio (com a janela de tiro); 2) abrem as primeiras placas laterais (escamas de aço);
##  3) abrem as placas das pontas, levemente viradas para a frente.
## Alto o bastante para cobrir a cabeça de quem está em pé. A janela no meio da placa central, na altura do olho,
## é aberta: dá para atirar através dela.
## Cada placa é feita de pedacinhos de aço (15 cm) com vida: cada tiro deixa uma marca e escurece o pedaço; tiros
## demais no mesmo lugar arrancam o pedaço (ele voa) e fica um buraco. O resto continua segurando bala.
## Partida da equipe: os outros jogadores veem o escudo montar e os pedaços que caem.
## SKINS: "padrao" (aço gasto com faixa amarela) e "grafite" (mural pichado com DEADZONE, coroa e respingos nas
## cores do jogo, só do lado de fora; por dentro só pintura vermelho-escura; arte em res://assets/shield, feita por
## tools/make_shield_skin.py). O escudo usa a skin de quem montou (Game.profile.shield_skin; por enquanto todas as
## contas têm a Grafite).
## "fenix" (Fênix Infernal, premium): pedra vulcânica com rachaduras de magma que brilham e pulsam, asas de fogo de
## ponta a ponta e um rubi com moldura de ouro (tools/make_shield_phoenix.py); por dentro, pedra com rachaduras
## fracas. Por enquanto é a que todas as contas usam.
extends Node3D

const PW := 0.9            # largura de cada placa
const PH := 1.9            # altura (cobre a cabeça de quem está em pé)
const TH := 0.05           # espessura do aço
const NX := 6              # pedaços na largura
const NY := 13             # pedaços na altura
const WIN := Rect2(-0.15, 1.35, 0.3, 0.45)   # janela de tiro na placa do meio (x, y, largura, altura)
const CELL_HP := 110.0     # vida de cada pedaço (um fuzil arranca com uns 5 tiros no mesmo lugar)
const MOUNT_T := 1.5       # tempo para montar
const ANG := 0.32          # quanto as placas laterais viram para a frente
const REACH := 1.2         # distância da frente do jogador até o escudo
const MAX_MARKS := 14      # marcas de tiro por pedaço

static var _steel: StandardMaterial3D
static var _dark: StandardMaterial3D
static var _skins := {}     # skin -> {p: material de cada placa, s: placa lisa, d: pés/moldura}
static var _two_shader: Shader
static var _glow_shader: Shader
## skins com arte própria: chave -> prefixo dos arquivos em res://assets/shield (_frente, _costas e, se brilhar,
## _frente_luz e _costas_luz)
const SKINS := {"grafite": "grafite", "fenix": "fenix"}
const SKIN_DEFAULT := "fenix"
static var _shape: BoxShape3D
static var _snd := {}
# malhas prontas (feitas uma vez): antes cada escudo montava ~14 mil vértices um a um no SurfaceTool ao aparecer
static var _geo_cache := {}   # tipo de placa -> por pedaço [posições, normais, uv] (36 vértices)
static var _intact := {}      # tipo de placa -> malha da placa inteira (sem dano), usada por todos os escudos
static var _legs_mesh: ArrayMesh

var main
var list := []             # escudos montados (ou montando)
var _bits := []            # pedaços voando: {n, v, w, t}
var ver := 0               # sobe a cada colisão de escudo arrancada (loot.gd confere de novo os itens escondidos)
var _seq := 0
var _reenvio := 0.0        # quem montou manda o escudo de novo de tempos em tempos (quem chegou atrasado também vê)

func setup(m) -> void:
	main = m

## tira todos os escudos (montados e pedaços voando): Contra Squad da sala personalizada, a cada rodada nova
func limpar() -> void:
	if not list.is_empty():
		ver += 1
	for S in list:
		if is_instance_valid(S.root):
			(S.root as Node3D).queue_free()
	list.clear()
	for B in _bits:
		if is_instance_valid(B.n):
			(B.n as Node3D).queue_free()
	_bits.clear()

# ---------------- montar ----------------
## onde o escudo ficaria se o jogador montasse agora (vazio = não dá: degrau, parede, outro escudo)
func spot_for(p: Node3D, yaw: float) -> Dictionary:
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var at := p.global_position + fwd * REACH
	var ss := get_world_3d().direct_space_state
	var ex: Array = [(p as CollisionObject3D).get_rid()] if p is CollisionObject3D else []
	# na frente precisa estar livre (nada no caminho do peito até a placa)
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 1.0, 0), at + fwd * 0.3 + Vector3(0, 1.0, 0), 1, ex)
	if not ss.intersect_ray(q).is_empty():
		return {}
	var g := ss.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.2, 0), at - Vector3(0, 2.0, 0), 1, ex))
	if g.is_empty():
		return {}
	var y := float((g.position as Vector3).y)
	if absf(y - p.global_position.y) > 0.6:
		return {}
	for S in list:
		if ((S.root as Node3D).global_position - Vector3(at.x, y, at.z)).length() < 1.6:
			return {}
	return {"pos": Vector3(at.x, y, at.z), "yaw": yaw}

## começa a montar (meu escudo): devolve false se não deu
func deploy_mine(p: Node3D, yaw: float) -> bool:
	var sp := spot_for(p, yaw)
	if sp.is_empty():
		return false
	_seq += 1
	var me := "L"
	if main and main.get("mnet") and main.mnet.get("me") != null:
		me = String(main.mnet.me)
	var id := "%s_%d_%d" % [me, _seq, Time.get_ticks_msec() % 100000]
	var sk := String(Game.profile.get("shield_skin", SKIN_DEFAULT))
	_send(_msg_o(_make(sp.pos, float(sp.yaw), id, sk)))
	return true

## rodada do Contra Squad (sala personalizada): escudo de outra rodada não volta
func _rodada() -> int:
	var c = main.get("contra") if main else null
	return int(c.get("round_n")) if c and is_instance_valid(c) else 0

func _meu(id: String) -> bool:
	var me := "L"
	if main and main.get("mnet") and main.mnet.get("me") != null:
		me = String(main.mnet.me)
	return id.begins_with(me + "_")

## mensagem do escudo montado: onde está, a pintura e os pedaços que já quebraram (bk = placa, pedaço, placa, pedaço...)
func _msg_o(S: Dictionary) -> Dictionary:
	var at: Vector3 = (S.root as Node3D).global_position
	var bk := []
	for pi in (S.plates as Array).size():
		var cells: Array = S.plates[pi].cells
		for ci in cells.size():
			if not bool(cells[ci].alive):
				bk.append(pi)
				bk.append(ci)
	return {"k": "shd", "a": "o", "id": String(S.id), "s": String(S.get("sk", SKIN_DEFAULT)), "x": snappedf(at.x, 0.01), "y": snappedf(at.y, 0.01),
		"z": snappedf(at.z, 0.01), "r": snappedf(float((S.root as Node3D).rotation.y), 0.001), "rn": _rodada(), "bk": bk}

func _make(pos: Vector3, yaw: float, id: String, skin := "padrao") -> Dictionary:
	var K := skin_mats(skin)
	var root := Node3D.new()
	add_child(root)
	root.global_position = pos
	root.rotation.y = yaw
	var body := Node3D.new()
	root.add_child(body)
	var S := {"id": id, "root": root, "body": body, "W": {-1: [], 1: []}, "plates": [], "u": 0.0, "t": 0.0, "done": false, "rb": 0.0, "K": K, "sk": skin}
	S.plates.append(_plate(S, body, 0.0, true))
	# pés de apoio atrás da placa do meio e a alça em cima
	var legs := MeshInstance3D.new()
	legs.mesh = _legs()
	legs.material_override = K.d
	body.add_child(legs)
	# placas laterais: duas de cada lado, cada uma presa na ponta da anterior (dobradiça)
	for side in [-1, 1]:
		var parent: Node3D = body
		var x0: float = side * PW * 0.5
		for k in 2:
			var hinge := Node3D.new()
			hinge.position = Vector3(x0, 0, 0)
			parent.add_child(hinge)
			S.plates.append(_plate(S, hinge, side * PW * 0.5, false))
			(S.W[side] as Array).append(hinge)
			parent = hinge
			x0 = side * PW
	_pose(S, 0.0)
	list.append(S)
	return S

## placa de aço feita de NX x NY pedaços (a do meio tem a janela de tiro)
func _plate(S: Dictionary, parent: Node3D, cx: float, center: bool) -> Dictionary:
	var P := {"S": S, "node": parent, "cx": cx, "center": center, "cells": [], "mi": null, "sb": null, "dirty": false}
	for L in _layout(cx, center):
		P.cells.append({"r": L.r, "hp": CELL_HP, "alive": not L.hole, "z": L.z, "marks": []})
	var mi := MeshInstance3D.new()
	mi.material_override = (S.K.p as Array)[(S.plates as Array).size()]
	parent.add_child(mi)
	P.mi = mi
	mi.mesh = _intact_mesh(cx, center)     # placa inteira: a malha pronta (a mesma de um _rebuild sem dano)
	return P

## os pedaços de uma placa (retângulo, buraco da janela de tiro, escama), na ordem usada em todo lugar
static func _layout(cx: float, center: bool) -> Array:
	var out := []
	var cw := PW / NX
	var ch := PH / NY
	for iy in NY:
		for ix in NX:
			var r := Rect2(cx - PW * 0.5 + ix * cw, iy * ch, cw, ch)
			var hole := center and WIN.has_point(r.get_center())
			# placas laterais: 3 escamas sobrepostas (cada faixa um pouco mais para trás)
			var band := 0 if center else iy * 3 / NY
			out.append({"r": r, "hole": hole, "z": band * 0.014})
	return out

static func _tipo(cx: float, center: bool) -> String:
	return "%s|%s" % [cx, center]

## vértices de cada pedaço da placa (feitos uma vez por tipo de placa)
static func _geo(cx: float, center: bool) -> Array:
	var key := _tipo(cx, center)
	if not _geo_cache.has(key):
		var x0 := cx - PW * 0.5
		var G := []
		for L in _layout(cx, center):
			var r: Rect2 = L.r
			var uv := Rect2((r.position.x - x0) / PW, 1.0 - (r.position.y + r.size.y) / PH, r.size.x / PW, r.size.y / PH)
			G.append(_box_arr(Transform3D(Basis(), Vector3(r.get_center().x, r.get_center().y, float(L.z))), Vector3(r.size.x, r.size.y, TH), uv))
		_geo_cache[key] = G
	return _geo_cache[key]

## malha da placa inteira (todos os pedaços com vida cheia, sem marcas), compartilhada por todos os escudos
static func _intact_mesh(cx: float, center: bool) -> ArrayMesh:
	var key := _tipo(cx, center)
	if not _intact.has(key):
		var cells := []
		for L in _layout(cx, center):
			cells.append({"alive": not L.hole, "hp": CELL_HP, "z": L.z, "marks": []})
		_intact[key] = _plate_mesh(cells, _geo(cx, center))
	return _intact[key]

## pés de apoio, alça e moldura da janela de tiro (iguais em todo escudo)
static func _legs() -> ArrayMesh:
	if _legs_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sx in [-1.0, 1.0]:
			_box(st, Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(sx * PW * 0.3, PH * 0.38, 0.32)), Vector3(0.05, PH * 0.8, 0.05), Color.WHITE, Rect2())
			_box(st, Transform3D(Basis(), Vector3(sx * PW * 0.3, 0.015, 0.5)), Vector3(0.12, 0.03, 0.25), Color.WHITE, Rect2())
		_box(st, Transform3D(Basis(), Vector3(0, PH - 0.04, 0.05)), Vector3(PW * 0.12, 0.1, 0.06), Color.WHITE, Rect2())
		# moldura escura da janela de tiro
		var wc := WIN.get_center()
		for dy in [-1.0, 1.0]:
			_box(st, Transform3D(Basis(), Vector3(wc.x, wc.y + dy * (WIN.size.y * 0.5 + 0.012), 0)), Vector3(WIN.size.x + 0.05, 0.025, TH + 0.03), Color.WHITE, Rect2())
		for dx in [-1.0, 1.0]:
			_box(st, Transform3D(Basis(), Vector3(wc.x + dx * (WIN.size.x * 0.5 + 0.012), wc.y, 0)), Vector3(0.025, WIN.size.y + 0.05, TH + 0.03), Color.WHITE, Rect2())
		_legs_mesh = st.commit()
	return _legs_mesh

## para a tela de carregamento (aquecer.gd): deixa prontas as malhas das placas e dos pés e devolve os materiais
## da skin do jogador e da padrão (o shader das placas compilava no primeiro escudo montado na partida)
static func aquecer_mats() -> Array:
	_legs()
	for t in [[0.0, true], [-PW * 0.5, false], [PW * 0.5, false]]:
		_intact_mesh(float(t[0]), bool(t[1]))
	var out := []
	var own := String(Game.profile.get("shield_skin", SKIN_DEFAULT))
	for sk in ([own] if own == SKIN_DEFAULT else [own, SKIN_DEFAULT]):
		var K := skin_mats(sk)
		out.append((K.p as Array)[0])
		out.append(K.s)
		out.append(K.d)
	return out

## desenha a placa: um bloquinho por pedaço vivo (mais escuro quanto mais apanhou) e as marcas de bala
func _rebuild(P: Dictionary) -> void:
	P.dirty = false
	(P.mi as MeshInstance3D).mesh = _plate_mesh(P.cells, _geo(float(P.cx), bool(P.center)))

## monta a malha com os vértices prontos de cada pedaço (append_array em vez de vértice por vértice)
static func _plate_mesh(cells: Array, G: Array) -> ArrayMesh:
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pu := PackedVector2Array()
	var pc := PackedColorArray()
	var c36 := PackedColorArray()
	var mcol := Color(0.07, 0.07, 0.075)
	for ci in cells.size():
		var c: Dictionary = cells[ci]
		if not c.alive:
			continue
		var g: Array = G[ci]
		var v := lerpf(0.5, 1.0, clampf(float(c.hp) / CELL_HP, 0.0, 1.0))
		pv.append_array(g[0])
		pn.append_array(g[1])
		pu.append_array(g[2])
		c36.resize((g[0] as PackedVector3Array).size())
		c36.fill(Color(v, v, v))
		pc.append_array(c36)
		# marcas de bala: quadradinho escuro virado para o lado s (+1 = +z)
		for mk in c.marks:
			var s: float = mk.z
			var p := Vector3(mk.x, mk.y, float(c.z) + s * (TH * 0.5 + 0.003))
			var r := 0.022
			var Q := [p + Vector3(-r, -r, 0), p + Vector3(r, -r, 0), p + Vector3(r, r, 0), p + Vector3(-r, r, 0)]
			for idx in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]):
				pv.append(Q[idx])
				pn.append(Vector3(0, 0, s))
				pu.append(Vector2(0.5, 0.5))
				pc.append(mcol)
	var m := ArrayMesh.new()
	if pv.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_NORMAL] = pn
	arr[Mesh.ARRAY_TEX_UV] = pu
	arr[Mesh.ARRAY_COLOR] = pc
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

# ---------------- colisão (só depois de montado) ----------------
func _collide(S: Dictionary) -> void:
	if _shape == null:
		_shape = BoxShape3D.new()
		_shape.size = Vector3(PW / NX + 0.01, PH / NY + 0.01, TH + 0.06)   # sobrepostos: bala não passa na emenda
	for P in S.plates:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.set_meta("shield", P)
		(P.node as Node3D).add_child(sb)
		for i in (P.cells as Array).size():
			var c: Dictionary = P.cells[i]
			if not c.alive:
				continue
			var cs := CollisionShape3D.new()
			cs.shape = _shape
			cs.position = Vector3((c.r as Rect2).get_center().x, (c.r as Rect2).get_center().y, float(c.z))
			cs.set_meta("cell", i)
			sb.add_child(cs)
			c["cs"] = cs
		P.sb = sb

## o raio bateu num escudo? (resultado de intersect_ray)
static func is_hit(h: Dictionary) -> bool:
	return not h.is_empty() and h.collider is StaticBody3D and (h.collider as Object).has_meta("shield")

## tiro que bateu no escudo (resultado de intersect_ray, direção da bala e dano)
func shot(h: Dictionary, d: Vector3, dmg: float) -> void:
	var sb := h.collider as StaticBody3D
	var P: Dictionary = sb.get_meta("shield")
	var own := sb.shape_find_owner(int(h.shape))
	var cs = sb.shape_owner_get_owner(own)
	if cs == null or not (cs as Object).has_meta("cell"):
		return
	_damage(P, int(cs.get_meta("cell")), h.position, d, dmg, true)

func _damage(P: Dictionary, ci: int, p: Vector3, d: Vector3, dmg: float, send: bool) -> void:
	var c: Dictionary = P.cells[ci]
	if not c.alive:
		return
	var nd := P.node as Node3D
	var lp := nd.to_local(p)
	var ld := nd.global_transform.basis.inverse() * d
	# marca no lado onde a bala bateu (indo para +z bate na frente, que fica em -z)
	var mk := {"x": clampf(lp.x, (c.r as Rect2).position.x + 0.012, (c.r as Rect2).end.x - 0.012),
		"y": clampf(lp.y, (c.r as Rect2).position.y + 0.012, (c.r as Rect2).end.y - 0.012), "z": -1.0 if ld.z > 0.0 else 1.0}
	(c.marks as Array).append(mk)
	if (c.marks as Array).size() > MAX_MARKS:
		(c.marks as Array).pop_front()
	c.hp = float(c.hp) - dmg
	_sfx("alvo_corpo", p, -4.0, randf_range(0.55, 0.7))
	if float(c.hp) <= 0.0:
		_break(P, ci, d, send)
	P.dirty = true

## arranca o pedaço: some da placa e da colisão, e um pedacinho de aço voa
func _break(P: Dictionary, ci: int, d: Vector3, send: bool, fx := true) -> void:
	var c: Dictionary = P.cells[ci]
	if not c.alive:
		return
	c.alive = false
	if c.has("cs") and is_instance_valid(c.cs):
		(c.cs as Node).queue_free()
		ver += 1                           # loot.gd confere de novo os itens escondidos atrás dos escudos
	P.dirty = true
	if not fx:
		return                             # (acerto pela rede) só some, sem pedaço voando nem som
	var nd := P.node as Node3D
	var r: Rect2 = c.r
	var at := nd.global_transform * Vector3(r.get_center().x, r.get_center().y, float(c.z))
	var bit := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(r.size.x * 0.9, r.size.y * 0.9, TH)
	bit.mesh = bm
	bit.material_override = (P.S as Dictionary).K.s
	add_child(bit)
	bit.global_transform = Transform3D(nd.global_transform.basis, at)
	var dir := d.normalized()
	_bits.append({"n": bit, "v": dir * randf_range(2.5, 4.5) + Vector3(randf_range(-1, 1), randf_range(1.5, 3.0), randf_range(-1, 1)),
		"w": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)), "t": 0.0})
	_sfx("lata", at, -2.0, randf_range(0.6, 0.8))
	P.dirty = true
	if send:
		var S: Dictionary = P.S
		_send({"k": "shd", "a": "b", "id": S.id, "p": (S.plates as Array).find(P), "c": ci,
			"dx": snappedf(dir.x, 0.01), "dy": snappedf(dir.y, 0.01), "dz": snappedf(dir.z, 0.01)})

# ---------------- animação ----------------
func _process(dt: float) -> void:
	_reenvio -= dt
	if _reenvio <= 0.0:
		_reenvio = 2.5
		if main and main.get("mnet"):
			for S in list:
				if _meu(String(S.id)):
					_send(_msg_o(S))
	for S in list:
		if not S.done:
			var u0: float = S.u
			S.t = float(S.t) + dt
			S.u = minf(1.0, float(S.t) / MOUNT_T)
			_pose(S, S.u)
			# estalo de metal a cada etapa
			for k in [0.05, 0.38, 0.68, 0.98]:
				if u0 < k and float(S.u) >= k:
					_sfx("escopeta_bomba", (S.root as Node3D).global_position + Vector3(0, 1.0, 0), -6.0, 0.62 + k * 0.2)
			if float(S.u) >= 1.0:
				S.done = true
				_collide(S)
		S.rb = float(S.rb) - dt
		if float(S.rb) <= 0.0:
			for P in S.plates:
				if P.dirty:
					_rebuild(P)
					S.rb = 0.08       # no máximo ~12 redesenhos por segundo (rajada não pesa)
	for i in range(_bits.size() - 1, -1, -1):
		var B: Dictionary = _bits[i]
		var n := B.n as Node3D
		B.t = float(B.t) + dt
		B.v = (B.v as Vector3) + Vector3(0, -9.8, 0) * dt
		n.global_position += (B.v as Vector3) * dt
		n.rotation += (B.w as Vector3) * dt
		if float(B.t) > 1.6:
			n.queue_free()
			_bits.remove_at(i)

static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)

## u: 0 = fechado deitado no chão; 1 = aberto
func _pose(S: Dictionary, u: float) -> void:
	var a := _ease(u / 0.35)
	var b := _ease((u - 0.35) / 0.3)
	var c := _ease((u - 0.65) / 0.35)
	(S.body as Node3D).rotation.x = -(1.0 - a) * PI * 0.5      # a placa do meio levanta
	(S.body as Node3D).position.y = (1.0 - a) * 0.03
	# laterais: dobradas para trás (quase 180°) -> abertas, as pontas viradas um pouco para o lado de quem está
	# atrás (o escudo envolve o jogador)
	for side in [-1, 1]:
		var W: Array = S.W[side]
		(W[0] as Node3D).rotation.y = lerpf(-side * PI * 0.98, -side * ANG, b)
		(W[1] as Node3D).rotation.y = lerpf(-side * PI * 0.98, -side * ANG * 0.9, c)

# ---------------- rede (partida da equipe) ----------------
func _send(d: Dictionary) -> void:
	if main and main.get("mnet") and main.mnet.has_method("send_ping"):
		main.mnet.send_ping(d)

func net_event(d: Dictionary) -> void:
	var id := String(d.get("id", ""))
	var S := {}
	for s in list:
		if String(s.id) == id:
			S = s
	match String(d.get("a", "")):
		"o":
			if d.has("rn") and int(d.rn) != _rodada():
				return                             # escudo de outra rodada (já foi limpo aqui)
			if S.is_empty():
				S = _make(Vector3(float(d.x), float(d.y), float(d.z)), float(d.r), id, String(d.get("s", "padrao")))
			var bk = d.get("bk", [])
			if bk is Array:
				var pl: Array = S.plates
				for j in range(0, (bk as Array).size() - 1, 2):
					var pn := int(bk[j])
					var ci := int(bk[j + 1])
					if pn >= 0 and pn < pl.size() and ci >= 0 and ci < (pl[pn].cells as Array).size():
						_break(pl[pn], ci, Vector3.FORWARD, false, false)
		"b":
			if not S.is_empty():
				var pn := int(d.get("p", -1))
				var ci := int(d.get("c", -1))
				if pn >= 0 and pn < (S.plates as Array).size() and ci >= 0 and ci < (S.plates[pn].cells as Array).size():
					_break(S.plates[pn], ci, Vector3(float(d.get("dx", 0)), float(d.get("dy", 0)), float(d.get("dz", 1))), false)

# ---------------- malha ----------------
## bloco com as 6 faces (uv só na frente e atrás; nos lados um cantinho da textura)
static func _box(st: SurfaceTool, xf: Transform3D, sz: Vector3, col: Color, uv: Rect2) -> void:
	var g := _box_arr(xf, sz, uv)
	var pv: PackedVector3Array = g[0]
	var pn: PackedVector3Array = g[1]
	var pu: PackedVector2Array = g[2]
	for k in pv.size():
		st.set_color(col)
		st.set_normal(pn[k])
		st.set_uv(pu[k])
		st.add_vertex(pv[k])

const _FACES := [
	[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
	[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)], [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
	[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)]]
const _CANTO_UV := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]

## os 36 vértices do bloco: [posições, normais, uv] (a mesma conta de sempre, só que em listas prontas)
static func _box_arr(xf: Transform3D, sz: Vector3, uv: Rect2) -> Array:
	var h := sz * 0.5
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pu := PackedVector2Array()
	for f in _FACES:
		var n: Vector3 = f[0]
		var t: Vector3 = f[1]
		var b: Vector3 = f[2]
		var c := n * h
		var et := t * h
		var eb := b * h
		var P := [c - et - eb, c + et - eb, c + et + eb, c - et + eb]
		var front := absf(n.z) > 0.5
		var nw := (xf.basis * n).normalized()
		for idx in [0, 1, 2, 0, 2, 3]:
			pn.append(nw)
			var u2: Vector2 = _CANTO_UV[idx]
			if front and uv.size.x > 0.0:
				var ux := u2.x if n.z > 0.0 else 1.0 - u2.x
				pu.append(uv.position + Vector2(ux * uv.size.x, u2.y * uv.size.y))
			else:
				pu.append(Vector2(0.02, 0.02) + u2 * 0.03)
			pv.append(xf * (P[idx] as Vector3))
	return [pv, pn, pu]

## materiais de uma skin (feitos uma vez): "p" = um por placa (0 meio, 1-2 lado -x, 3-4 lado +x),
## "s" = placa lisa (pedaços que voam e o escudo dobrado), "d" = pés e moldura da janela
static func skin_mats(skin: String) -> Dictionary:
	_mats()
	if not SKINS.has(skin):
		return {"p": [_steel, _steel, _steel, _steel, _steel], "s": _steel, "d": _dark}
	if not _skins.has(skin):
		var base := "res://assets/shield/" + String(SKINS[skin])
		var glow := ResourceLoader.exists(base + "_frente_luz.png")
		var fr: Texture2D = load(base + "_frente.png")
		var bk: Texture2D = load(base + "_costas.png")
		var fl: Image = null
		if glow:
			fl = (load(base + "_frente_luz.png") as Texture2D).get_image()
			if fl.is_compressed():
				fl.decompress()
		var img := fr.get_image()
		if img.is_compressed():
			img.decompress()
		var pw := img.get_width() / 5
		# quem está na frente vê, da esquerda para a direita: ponta +x, placa +x, meio, placa -x, ponta -x
		var slot := [2, 3, 4, 1, 0]
		var mats := []
		for i in 5:
			var part := img.get_region(Rect2i(slot[i] * pw, 0, pw, img.get_height()))
			part.flip_x()      # a face da frente usa a textura espelhada
			part.generate_mipmaps()
			var m := _two_sided(ImageTexture.create_from_image(part), bk, glow)
			if glow:
				var gp := fl.get_region(Rect2i(slot[i] * pw, 0, pw, fl.get_height()))
				gp.flip_x()
				gp.generate_mipmaps()
				m.set_shader_parameter("art_glow", ImageTexture.create_from_image(gp))
				m.set_shader_parameter("plain_glow", load(base + "_costas_luz.png"))
			mats.append(m)
		var plain := StandardMaterial3D.new()
		plain.albedo_texture = bk
		plain.vertex_color_use_as_albedo = true
		plain.metallic = 0.35
		plain.roughness = 0.6
		plain.cull_mode = BaseMaterial3D.CULL_DISABLED
		plain.disable_receive_shadows = true
		var frame := StandardMaterial3D.new()
		frame.albedo_color = Color(0.86, 0.62, 0.18) if skin == "fenix" else Color(0.1, 0.09, 0.1)
		frame.metallic = 0.5
		frame.roughness = 0.5
		frame.cull_mode = BaseMaterial3D.CULL_DISABLED
		if skin == "fenix":
			frame.metallic = 0.85
			frame.roughness = 0.3
			frame.emission_enabled = true
			frame.emission = Color(0.5, 0.3, 0.05)
			frame.emission_energy_multiplier = 0.35
		_skins[skin] = {"p": mats, "s": plain, "d": frame}
	return _skins[skin]

## placa pintada: o desenho só do lado de fora (-z, virado para o inimigo); por dentro, onde o jogador se
## esconde, só a pintura lisa
static func _two_sided(art: Texture2D, plain: Texture2D, glow := false) -> ShaderMaterial:
	if glow:
		if _glow_shader == null:
			_glow_shader = Shader.new()
			_glow_shader.code = """shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap;
uniform sampler2D plain : source_color, filter_linear_mipmap;
uniform sampler2D art_glow : filter_linear_mipmap;
uniform sampler2D plain_glow : filter_linear_mipmap;
varying float side;
void vertex() { side = NORMAL.z; }
void fragment() {
	bool fr = side < -0.5;
	vec3 c = fr ? texture(art, UV).rgb : texture(plain, UV).rgb;
	float e = fr ? texture(art_glow, UV).r : texture(plain_glow, UV).r;
	// o magma pulsa e corre pelas rachaduras (ondas subindo)
	float flow = 0.6 + 0.4 * sin(TIME * 2.4 - UV.y * 10.0 + UV.x * 4.0);
	float beat = 0.85 + 0.15 * sin(TIME * 5.3);
	ALBEDO = c * COLOR.rgb;
	EMISSION = vec3(1.0, 0.38, 0.06) * e * e * 2.4 * flow * beat * COLOR.r;
	METALLIC = 0.3;
	ROUGHNESS = 0.55;
}
"""
		var gm := ShaderMaterial.new()
		gm.shader = _glow_shader
		gm.set_shader_parameter("art", art)
		gm.set_shader_parameter("plain", plain)
		return gm
	if _two_shader == null:
		_two_shader = Shader.new()
		_two_shader.code = """shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap;
uniform sampler2D plain : source_color, filter_linear_mipmap;
varying float side;
void vertex() { side = NORMAL.z; }
void fragment() {
	vec3 c = side < -0.5 ? texture(art, UV).rgb : texture(plain, UV).rgb;
	ALBEDO = c * COLOR.rgb;
	METALLIC = 0.35;
	ROUGHNESS = 0.6;
}
"""
	var m := ShaderMaterial.new()
	m.shader = _two_shader
	m.set_shader_parameter("art", art)
	m.set_shader_parameter("plain", plain)
	return m

# ---------------- materiais (aço gasto com rebites e faixa de aviso embaixo) ----------------
static func _mats() -> void:
	if _steel:
		return
	var w := 256
	var hh := 512
	var img := Image.create(w, hh, false, Image.FORMAT_RGB8)
	img.fill(Color8(93, 100, 105))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 9000:
		var v := rng.randi_range(70, 130)
		var c := Color8(v, v + 6, v + 10)
		var x := rng.randi_range(0, w - 1)
		var y := rng.randi_range(0, hh - 1)
		img.set_pixel(x, y, img.get_pixel(x, y).lerp(c, 0.35))
	# riscos
	for i in 70:
		var x := rng.randi_range(0, w - 1)
		var y := rng.randi_range(0, hh - 1)
		var dx := rng.randf_range(-1, 1)
		var dy := rng.randf_range(-0.2, 0.2)
		for k in rng.randi_range(10, 50):
			var px := clampi(x + int(dx * k), 0, w - 1)
			var py := clampi(y + int(dy * k), 0, hh - 1)
			img.set_pixel(px, py, img.get_pixel(px, py).lerp(Color8(200, 205, 210), 0.25))
	# ferrugem
	for i in 18:
		var cx := rng.randi_range(0, w - 1)
		var cy := rng.randi_range(0, hh - 1)
		var rr := rng.randi_range(4, 14)
		for y in range(cy - rr, cy + rr):
			for x in range(cx - rr, cx + rr):
				if x >= 0 and y >= 0 and x < w and y < hh and Vector2(x - cx, (y - cy) * 1.6).length() < rr:
					img.set_pixel(x, y, img.get_pixel(x, y).lerp(Color8(120, 70, 30), 0.22))
	# borda escura e rebites
	for x in w:
		for t in 4:
			img.set_pixel(x, t + 4, Color8(34, 37, 40))
			img.set_pixel(x, hh - 9 + t, Color8(34, 37, 40))
	for y in hh:
		for t in 4:
			img.set_pixel(t + 4, y, Color8(34, 37, 40))
			img.set_pixel(w - 9 + t, y, Color8(34, 37, 40))
	for ry in [18, hh - 70]:
		for rx in range(18, w, 44):
			for y in range(ry - 4, ry + 5):
				for x in range(rx - 4, rx + 5):
					if Vector2(x - rx, y - ry).length() <= 4.2:
						img.set_pixel(x, y, Color8(42, 45, 48) if Vector2(x - rx + 1, y - ry + 1).length() > 1.6 else Color8(154, 161, 167))
	# faixa de aviso amarela e preta embaixo
	for y in range(hh - 56, hh - 14):
		for x in range(12, w - 12):
			var band := int(floor((x + (y - (hh - 56)) * 0.6) / 13.0)) % 2
			img.set_pixel(x, y, Color8(214, 166, 25) if band == 0 else Color8(30, 30, 30))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_steel = StandardMaterial3D.new()
	_steel.albedo_texture = tex
	_steel.vertex_color_use_as_albedo = true
	_steel.metallic = 0.65
	_steel.roughness = 0.5
	_steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	_dark = StandardMaterial3D.new()
	_dark.albedo_color = Color(0.16, 0.17, 0.18)
	_dark.metallic = 0.6
	_dark.roughness = 0.45
	_dark.cull_mode = BaseMaterial3D.CULL_DISABLED

## escudo fechado (dobrado) para o chão, a mochila e a foto do item: placa do meio deitada com as laterais em cima
static func folded_mesh() -> ArrayMesh:
	var K := skin_mats(String(Game.profile.get("shield_skin", SKIN_DEFAULT)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := 0.32          # tamanho de "maleta"
	for k in 5:
		var y := TH * s * (k + 0.5) * 1.15
		_box(st, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, y, 0)), Vector3(PW * s, PH * s, TH * s), Color(1, 1, 1) if k == 0 else Color(0.85, 0.85, 0.85), Rect2(0, 0, 1, 1))
	_box(st, Transform3D(Basis(), Vector3(0, TH * s * 6.2, PH * s * 0.45)), Vector3(PW * s * 0.25, 0.03, 0.03), Color(0.25, 0.25, 0.25), Rect2())
	var m := st.commit()
	m.surface_set_material(0, K.s)
	return m

func _sfx(name: String, at: Vector3, vol: float, pitch: float) -> void:
	if main == null or main.get("player") == null:
		return
	if at.distance_to((main.player as Node3D).global_position) > 90.0:
		return
	if not _snd.has(name):
		_snd[name] = load("res://assets/sfx/armas/%s.ogg" % name)
	var p := AudioStreamPlayer3D.new()
	p.stream = _snd[name]
	p.volume_db = vol
	p.pitch_scale = pitch
	p.unit_size = 6.0
	add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)
