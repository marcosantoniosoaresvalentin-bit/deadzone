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
## SKINS: "padrao" (aço gasto com faixa amarela) e "dz" (DZ Dourada: aço preto escamado, bordas, rebites e
## faixa dourados, moldura da janela dourada e o medalhão da moeda DZ na placa do meio). O escudo usa a skin de
## quem montou (Game.profile.shield_skin; por enquanto todas as contas têm a DZ Dourada).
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
static var _skins := {}     # skin -> {c: placa do meio, s: placas laterais, d: pés/moldura}
const SKIN_DEFAULT := "dz"
static var _shape: BoxShape3D
static var _snd := {}

var main
var list := []             # escudos montados (ou montando)
var _bits := []            # pedaços voando: {n, v, w, t}
var _seq := 0

func setup(m) -> void:
	main = m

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
	_make(sp.pos, float(sp.yaw), id, sk)
	_send({"k": "shd", "a": "o", "id": id, "s": sk, "x": snappedf(sp.pos.x, 0.01), "y": snappedf(sp.pos.y, 0.01), "z": snappedf(sp.pos.z, 0.01), "r": snappedf(float(sp.yaw), 0.001)})
	return true

func _make(pos: Vector3, yaw: float, id: String, skin := "padrao") -> Dictionary:
	var K := skin_mats(skin)
	var root := Node3D.new()
	add_child(root)
	root.global_position = pos
	root.rotation.y = yaw
	var body := Node3D.new()
	root.add_child(body)
	var S := {"id": id, "root": root, "body": body, "W": {-1: [], 1: []}, "plates": [], "u": 0.0, "t": 0.0, "done": false, "rb": 0.0, "K": K}
	S.plates.append(_plate(S, body, 0.0, true))
	# pés de apoio atrás da placa do meio e a alça em cima
	var legs := MeshInstance3D.new()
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
	legs.mesh = st.commit()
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
	var cw := PW / NX
	var ch := PH / NY
	for iy in NY:
		for ix in NX:
			var r := Rect2(cx - PW * 0.5 + ix * cw, iy * ch, cw, ch)
			var hole := center and WIN.has_point(r.get_center())
			# placas laterais: 3 escamas sobrepostas (cada faixa um pouco mais para trás)
			var band := 0 if center else iy * 3 / NY
			P.cells.append({"r": r, "hp": CELL_HP, "alive": not hole, "z": band * 0.014, "marks": []})
	var mi := MeshInstance3D.new()
	mi.material_override = S.K.c if center else S.K.s
	parent.add_child(mi)
	P.mi = mi
	_rebuild(P)
	return P

## desenha a placa: um bloquinho por pedaço vivo (mais escuro quanto mais apanhou) e as marcas de bala
func _rebuild(P: Dictionary) -> void:
	P.dirty = false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0: float = float(P.cx) - PW * 0.5
	for c in P.cells:
		if not c.alive:
			continue
		var r: Rect2 = c.r
		var v := lerpf(0.5, 1.0, clampf(float(c.hp) / CELL_HP, 0.0, 1.0))
		var uv := Rect2((r.position.x - x0) / PW, 1.0 - (r.position.y + r.size.y) / PH, r.size.x / PW, r.size.y / PH)
		_box(st, Transform3D(Basis(), Vector3(r.get_center().x, r.get_center().y, float(c.z))), Vector3(r.size.x, r.size.y, TH), Color(v, v, v), uv)
		for mk in c.marks:
			var s: float = mk.z
			var p := Vector3(mk.x, mk.y, float(c.z) + s * (TH * 0.5 + 0.003))
			_quad(st, p, 0.022, s, Color(0.07, 0.07, 0.075))
	var m := st.commit()
	(P.mi as MeshInstance3D).mesh = m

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
func _break(P: Dictionary, ci: int, d: Vector3, send: bool) -> void:
	var c: Dictionary = P.cells[ci]
	if not c.alive:
		return
	c.alive = false
	if c.has("cs") and is_instance_valid(c.cs):
		(c.cs as Node).queue_free()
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
			if S.is_empty():
				_make(Vector3(float(d.x), float(d.y), float(d.z)), float(d.r), id, String(d.get("s", "padrao")))
		"b":
			if not S.is_empty():
				var pn := int(d.get("p", -1))
				var ci := int(d.get("c", -1))
				if pn >= 0 and pn < (S.plates as Array).size() and ci >= 0 and ci < (S.plates[pn].cells as Array).size():
					_break(S.plates[pn], ci, Vector3(float(d.get("dx", 0)), float(d.get("dy", 0)), float(d.get("dz", 1))), false)

# ---------------- malha ----------------
## bloco com as 6 faces (uv só na frente e atrás; nos lados um cantinho da textura)
static func _box(st: SurfaceTool, xf: Transform3D, sz: Vector3, col: Color, uv: Rect2) -> void:
	var h := sz * 0.5
	var faces := [
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)], [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)]]
	for f in faces:
		var n: Vector3 = f[0]
		var t: Vector3 = f[1]
		var b: Vector3 = f[2]
		var c := n * h
		var et := t * h
		var eb := b * h
		var P := [c - et - eb, c + et - eb, c + et + eb, c - et + eb]
		var front := absf(n.z) > 0.5
		var U := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		var nw := (xf.basis * n).normalized()
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.set_normal(nw)
			var u2: Vector2 = U[idx]
			if front and uv.size.x > 0.0:
				var ux := u2.x if n.z > 0.0 else 1.0 - u2.x
				st.set_uv(uv.position + Vector2(ux * uv.size.x, u2.y * uv.size.y))
			else:
				st.set_uv(Vector2(0.02, 0.02) + u2 * 0.03)
			st.add_vertex(xf * (P[idx] as Vector3))

## marca de bala: quadradinho escuro virado para o lado s (+1 = +z)
static func _quad(st: SurfaceTool, p: Vector3, r: float, s: float, col: Color) -> void:
	var P := [p + Vector3(-r, -r, 0), p + Vector3(r, -r, 0), p + Vector3(r, r, 0), p + Vector3(-r, r, 0)]
	var order := [0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]
	for idx in order:
		st.set_color(col)
		st.set_normal(Vector3(0, 0, s))
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(P[idx])

## materiais de uma skin (feitos uma vez)
static func skin_mats(skin: String) -> Dictionary:
	_mats()
	if skin != "dz":
		return {"c": _steel, "s": _steel, "d": _dark}
	if not _skins.has(skin):
		var side := _dz_img(false)
		var mid := _dz_img(true)
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(0.86, 0.64, 0.16)
		gold.metallic = 0.85
		gold.roughness = 0.32
		gold.cull_mode = BaseMaterial3D.CULL_DISABLED
		var smat := _dz_mat(side)
		_skins[skin] = {"c": _dz_front(mid, smat.albedo_texture), "s": smat, "d": gold}
	return _skins[skin]

static func _dz_mat(img: Image) -> StandardMaterial3D:
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.vertex_color_use_as_albedo = true
	m.metallic = 0.7
	m.roughness = 0.38
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## placa do meio: a arte (com o medalhão) só no lado de fora (-z, de frente para o inimigo); por dentro, aço liso
static func _dz_front(img: Image, plain: Texture2D) -> ShaderMaterial:
	img.generate_mipmaps()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap;
uniform sampler2D plain : source_color, filter_linear_mipmap;
varying float side;
void vertex() { side = NORMAL.z; }
void fragment() {
	vec3 c = side > 0.0 ? texture(plain, UV).rgb : texture(art, UV).rgb;
	ALBEDO = c * COLOR.rgb;
	METALLIC = 0.7;
	ROUGHNESS = 0.38;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("art", ImageTexture.create_from_image(img))
	m.set_shader_parameter("plain", plain)
	return m

## DZ Dourada: aço preto com escamas (como o fundo da moeda), borda dourada com brilho, rebites dourados,
## faixa dourada e preta embaixo; a placa do meio leva o medalhão da moeda DZ abaixo da janela
static func _dz_img(center: bool) -> Image:
	var w := 256
	var hh := 512
	var img := Image.create(w, hh, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# escamas: grade de hexágonos escuros com a borda um pouco mais clara
	var R := 9.0
	for y in hh:
		for x in w:
			var q := Vector2(x, y * 1.15)
			var cell := Vector2(roundf(q.x / (R * 1.5)), 0.0)
			var off := fmod(cell.x, 2.0) * R * 0.87
			cell.y = roundf((q.y - off) / (R * 1.74))
			var cc := Vector2(cell.x * R * 1.5, cell.y * R * 1.74 + off)
			var dd := (q - cc).length() / R
			var v := 34.0 + 12.0 * clampf(1.0 - dd, 0.0, 1.0) + (14.0 if dd > 0.78 and dd < 0.95 else 0.0)
			v += rng.randf_range(-3.0, 3.0)
			img.set_pixel(x, y, Color8(int(v), int(v), int(v + 2.0)))
	# riscos finos claros
	for i in 40:
		var x := rng.randi_range(0, w - 1)
		var y := rng.randi_range(0, hh - 1)
		var dx := rng.randf_range(-1, 1)
		var dy := rng.randf_range(-0.25, 0.25)
		for k in rng.randi_range(8, 40):
			var px := clampi(x + int(dx * k), 0, w - 1)
			var py := clampi(y + int(dy * k), 0, hh - 1)
			img.set_pixel(px, py, img.get_pixel(px, py).lerp(Color8(120, 120, 125), 0.3))
	# borda dourada (com faixa de brilho no meio e linha escura por dentro)
	var B := 12
	for y in hh:
		for x in w:
			var e := mini(mini(x, w - 1 - x), mini(y, hh - 1 - y))
			if e < B:
				img.set_pixel(x, y, _gold(float(e) / B, x + y))
			elif e < B + 2:
				img.set_pixel(x, y, Color8(10, 8, 4))
	# rebites dourados (em cima e em cima da faixa)
	for ry in [22, hh - 66]:
		for rx in range(22, w - 10, 42):
			for y in range(ry - 5, ry + 6):
				for x in range(rx - 5, rx + 6):
					var dv := Vector2(x - rx, y - ry)
					if dv.length() <= 5.2:
						var hl := clampf(1.0 - Vector2(x - rx + 2, y - ry + 2).length() / 5.0, 0.0, 1.0)
						img.set_pixel(x, y, Color8(150, 104, 18).lerp(Color8(255, 226, 120), hl) if dv.length() < 4.4 else Color8(40, 28, 6))
	# faixa de aviso dourada e preta embaixo
	for y in range(hh - 54, hh - 14):
		for x in range(14, w - 14):
			var band := int(floor((x + (y - (hh - 54)) * 0.6) / 13.0)) % 2
			img.set_pixel(x, y, _gold(0.5, x * 2 + y) if band == 0 else Color8(14, 12, 10))
	if center:
		_medal(img, Vector2(w * 0.5, 250.0), 82.0)
	return img

## tom de ouro: t = 0 na beirada, 0,5 brilho, 1 dentro; k varia o brilho
static func _gold(t: float, k: int) -> Color:
	var base := Color8(176, 124, 22)
	var hi := Color8(255, 222, 110)
	var g := 1.0 - absf(t - 0.45) * 2.0
	var c := base.lerp(hi, clampf(g, 0.0, 1.0) * 0.85)
	return c.lerp(Color8(120, 80, 12), 0.15 * sin(float(k) * 0.07) + 0.15)

## medalhão: a moeda DZ (coroa + DZ) colada na placa, com sombra embaixo
static func _medal(img: Image, at: Vector2, r: float) -> void:
	var t: Texture2D = load("res://assets/ui/moeda_dz_loja.png")
	if t == null:
		return
	var coin := t.get_image()
	if coin.is_compressed():
		coin.decompress()
	coin.convert(Image.FORMAT_RGBA8)
	var d := int(r * 2.0)
	coin.resize(d, d, Image.INTERPOLATE_LANCZOS)
	coin.flip_x()       # o lado de fora usa a textura espelhada: assim o DZ fica certo para quem olha de frente
	var x0 := int(at.x - r)
	var y0 := int(at.y - r)
	for y in d:
		for x in d:
			var px := x0 + x
			var py := y0 + y
			if px < 0 or py < 0 or px >= img.get_width() or py >= img.get_height():
				continue
			# sombra deslocada
			var sx := x - 3
			var sy := y - 4
			if sx >= 0 and sy >= 0 and coin.get_pixel(sx, sy).a > 0.5:
				img.set_pixel(px, py, img.get_pixel(px, py).darkened(0.55))
	for y in d:
		for x in d:
			var c := coin.get_pixel(x, y)
			var px := x0 + x
			var py := y0 + y
			if c.a > 0.01 and px >= 0 and py >= 0 and px < img.get_width() and py < img.get_height():
				img.set_pixel(px, py, img.get_pixel(px, py).lerp(Color(c.r, c.g, c.b), c.a))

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
