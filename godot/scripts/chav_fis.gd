## Chaveiros pendurados na mochila: nas costas (mochila_fis.gd) e na vitrine do editor da mochila (mochila_editor.gd).
## Cada chaveiro é um pêndulo duplo de pontos (verlet em passos fixos de 1/60 s): a corrente, do mosquetão preso na
## argolinha da mochila até a argola do pingente, e o pingente, do olhal até o meio dele. Gravidade, resistência do ar
## (em relação à mochila: andando reto ele fica quieto, balança quando a mochila acelera), um pouco de giro em volta do
## próprio eixo e encosto na mochila: o plano de cada gancho (metadado "ganchos" do corpo) não deixa atravessar, e
## encostado ele escorrega com atrito, sem quicar.
## simular = false (longe): pendurados retos, sem conta.
extends RefCounted

const CAT = preload("res://scripts/chaveiros.gd")
const PASSO := 1.0 / 60.0
const CORRENTE := 0.040      # comprimento da corrente (tools/build_chaveiros.gd)
const AR := 2.0              # amortecimento do balanço (1/s)
const ATRITO := 10.0         # atrito encostado na mochila (1/s)
const ACC := 6.0             # m/s²: o chaveiro sente o gancho acelerar no máximo isto, e a aceleração muda aos poucos
const W_F := TAU * 2.2       # (o personagem para e arranca num quadro só; sem isso o tranco jogaria o chaveiro de
                             # ponta-cabeça)
const VENTO := 0.3           # 1/s: andando, o ar empurra o chaveiro para trás (correndo, uns 10 graus)
const G := Vector3(0.0, -9.8, 0.0)
const W_GIRO := TAU * 1.1    # giro em volta do eixo: mola, amortecimento, quanto o balanço de lado puxa, limite
const Z_GIRO := 0.2
const K_GIRO := 9.0
const MAX_GIRO := 0.65

static var _malhas := {}

var pai: Node3D
var itens: Array = []
var _ver := true
var _g: Array = []           # ganchos e tamanho do último montar (para atualizar)
var _e := 1.0

static func malha(id: String) -> Mesh:
	if not _malhas.has(id):
		var p := "res://assets/chaveiros/%s.res" % id
		_malhas[id] = load(p) if ResourceLoader.exists(p) else null
	return _malhas[id]

## tela de carregamento: as malhas de todos os pingentes e correntes ficam GUARDADAS em _malhas (antes o aquecer lia,
## pegava os materiais e soltava; o primeiro chaveiro da partida lia o arquivo de novo no meio do jogo). A memoria.gd
## solta tudo no fim da partida
static func aquecer_mats() -> Array:
	var out := []
	for id in CAT.ITENS.keys() + ["corrente_ouro", "corrente_prata"]:
		var m := malha(String(id))
		if m == null:
			continue
		for i in m.get_surface_count():
			var mt := m.surface_get_material(i)
			if mt:
				out.append(mt)
	return out

## pendura: ganchos = metadado "ganchos" do corpo da mochila (6, na ordem de CAT.LUGARES); ids = os 6 lugares
## ("" = vazio); e = tamanho dos chaveiros (nível da mochila)
func montar(p: Node3D, ganchos: Array, ids: Array, e: float) -> void:
	limpar()
	pai = p
	_g = ganchos
	_e = e
	for k in mini(ganchos.size(), ids.size()):
		var it := _novo(k, String(ids[k]))
		if not it.is_empty():
			itens.append(it)
	_ver = true

## só os lugares que mudaram (editor da mochila): os outros continuam balançando como estavam
func atualizar(ids: Array) -> void:
	if pai == null:
		return
	var velhos := {}
	for it: Dictionary in itens:
		velhos[int(it.k)] = it
	var out := []
	for k in mini(_g.size(), ids.size()):
		var id := String(ids[k])
		var it: Dictionary = velhos.get(k, {})
		if not it.is_empty() and String(it.id) == id:
			out.append(it)
			velhos.erase(k)
			continue
		var n := _novo(k, id)
		if not n.is_empty():
			out.append(n)
	for k in velhos:
		_soltar(velhos[k])
	itens = out

func _novo(k: int, id: String) -> Dictionary:
	if id == "" or not CAT.ITENS.has(id):
		return {}
	var mp := malha(id)
	var mc := malha("corrente_" + CAT.corrente(id))
	if mp == null or mc == null:
		return {}
	var bb := mp.get_aabb()
	var it := {"k": k, "g": _g[k], "id": id, "e": _e, "ok": false,
		"lp": clampf(float(mp.get_meta("altura", 0.04)) * 0.5, 0.01, 0.035),
		"off": maxf(absf(bb.position.z), absf(bb.end.z)) + 0.0012,
		"p1": Vector3.ZERO, "q1": Vector3.ZERO, "p2": Vector3.ZERO, "q2": Vector3.ZERO, "h0": Vector3.ZERO,
		"tw": 0.0, "tv": 0.0}
	it["mc"] = _mi(mc)
	it["mp"] = _mi(mp)
	(it.mc as MeshInstance3D).visible = _ver
	(it.mp as MeshInstance3D).visible = _ver
	return it

static func _soltar(it: Dictionary) -> void:
	for k in ["mc", "mp"]:
		var mi = it.get(k)
		if is_instance_valid(mi):
			(mi as Node).queue_free()

func _mi(m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mi)
	return mi

func limpar() -> void:
	for it: Dictionary in itens:
		_soltar(it)
	itens.clear()

func mostrar(v: bool) -> void:
	_ver = v
	for it: Dictionary in itens:
		(it.mc as MeshInstance3D).visible = v
		(it.mp as MeshInstance3D).visible = v

## C = corpo da mochila (malha -> mundo) neste quadro; dt em segundos
func passo(C: Transform3D, dt: float, simular: bool) -> void:
	var sc := C.basis.get_scale().x
	for it: Dictionary in itens:
		var g: Dictionary = it.g
		var e: float = float(it.e) * sc
		var lc := CORRENTE * e
		var lp: float = float(it.lp) * e
		var off: float = float(it.off) * e
		var hk: Vector3 = C * (g.p as Vector3)
		var O: Vector3 = C * (g.o as Vector3)
		var N: Vector3 = (C.basis * (g.n as Vector3)).normalized()
		var p1: Vector3 = it.p1
		var q1: Vector3 = it.q1
		var p2: Vector3 = it.p2
		var q2: Vector3 = it.q2
		if not simular or not bool(it.ok) or dt <= 0.0 or hk.distance_to(it.h0) > 1.0:
			# pendurado reto (encostado na mochila se ela estiver por baixo)
			p1 = _fora(hk + Vector3.DOWN * lc, O, N, 0.002 * e)
			p1 = hk + (p1 - hk).normalized() * lc
			p2 = _fora(p1 + Vector3.DOWN * lp, O, N, off)
			p2 = p1 + (p2 - p1).normalized() * lp
			q1 = p1
			q2 = p2
			it.tw = 0.0
			it.tv = 0.0
			it.vf = Vector3.ZERO
			it.af = Vector3.ZERO
			it.ok = simular
			it.novo = true
		else:
			var n := clampi(ceili(dt / PASSO), 1, 4)
			var h := dt / n
			var amort := exp(-AR * h)
			var dh: Vector3 = (hk - (it.h0 as Vector3)) / n     # quanto o gancho anda em cada passo
			var hi: Vector3 = it.h0
			var gh := G * h * h
			var vf: Vector3 = it.get("vf", Vector3.ZERO)
			var af: Vector3 = it.get("af", Vector3.ZERO)
			if it.get("novo", false):
				# acabou de começar: já anda junto com a mochila
				q1 = p1 - dh
				q2 = p2 - dh
				vf = dh / h
				af = Vector3.ZERO
				it.novo = false
			for i in n:
				hi += dh
				# o gancho como o chaveiro sente: a velocidade segue a de verdade com aceleração limitada e sem
				# tranco; o resto do caminho do gancho leva o chaveiro inteiro junto, sem dar velocidade
				af += ((dh / h - vf) * (W_F * W_F) - af * (2.0 * W_F)) * h
				af = af.limit_length(ACC)
				vf += af * h
				var dhf := vf * h
				var sh := dh - dhf
				p1 += sh
				q1 += sh
				p2 += sh
				q2 += sh
				var v1: Vector3 = dhf + (p1 - q1 - dhf) * amort
				var v2: Vector3 = dhf + (p2 - q2 - dhf) * amort
				q1 = p1
				q2 = p2
				var ar := gh - Vector3(vf.x, 0.0, vf.z) * (VENTO * h * h)
				p1 += v1 + ar
				p2 += v2 + ar
				for _r in 2:
					p1 = hi + _dir(p1 - hi) * lc
					var d := p2 - p1
					var L := d.length()
					if L > 1e-6:
						var c := d * ((L - lp) / L)
						p1 += c * 0.3
						p2 -= c * 0.7
				p1 = hi + _dir(p1 - hi) * lc
				# encosto na mochila: empurra para fora, sem quicar, escorregando com atrito
				_encosta(p1, q1, O, N, 0.002 * e, dhf, h)
				p1 = _ep
				q1 = _eq
				_encosta(p2, q2, O, N, off, dhf, h)
				p2 = _ep
				q2 = _eq
			it.vf = vf
			it.af = af
			# giro em volta do próprio eixo: puxado pelo balanço
			var tw: float = it.tw
			var tv: float = it.tv
			var Yd := _dir(p1 - p2)
			var Xd := Yd.cross(_dir(N - Yd * N.dot(Yd)))
			var vside := (p2 - q2 - (p1 - q1)).dot(Xd) / maxf(h, 1e-4)
			tv += (K_GIRO * vside - W_GIRO * W_GIRO * tw - 2.0 * Z_GIRO * W_GIRO * tv) * dt
			tw = clampf(tw + tv * dt, -MAX_GIRO, MAX_GIRO)
			it.tw = tw
			it.tv = tv
		it.p1 = p1
		it.q1 = q1
		it.p2 = p2
		it.q2 = q2
		it.h0 = hk
		# pingente: olhal em p1, pendurado para p2, a frente virada para fora da mochila (e girada)
		var Y := _dir(p1 - p2)
		var Z := N - Y * N.dot(Y)
		Z = _dir(Z) if Z.length_squared() > 1e-8 else _dir(Y.cross(Vector3.RIGHT))
		var tw2: float = it.tw
		var Zp := Z.rotated(Y, tw2)
		(it.mp as MeshInstance3D).global_transform = Transform3D(Basis(Y.cross(Zp), Y, Zp) * e, p1)
		# corrente: do gancho até p1
		var Yc := _dir(hk - p1)
		var Zc := N - Yc * N.dot(Yc)
		Zc = _dir(Zc) if Zc.length_squared() > 1e-8 else Z
		Zc = Zc.rotated(Yc, tw2 * 0.4)
		(it.mc as MeshInstance3D).global_transform = Transform3D(Basis(Yc.cross(Zc), Yc, Zc) * e, hk)

static func _dir(v: Vector3) -> Vector3:
	var l := v.length()
	return v / l if l > 1e-9 else Vector3.DOWN

## ponto p empurrado para o lado de fora do plano (O, N) com folga off
static func _fora(p: Vector3, O: Vector3, N: Vector3, off: float) -> Vector3:
	var d := (p - O).dot(N) - off
	return p - N * d if d < 0.0 else p

## encosto: p fora do plano; a velocidade (p - q, em relação à mochila, que anda dh por passo) perde o que ia para
## dentro e escorrega com atrito. Resultado em _ep / _eq (sem montar uma lista nova a cada passo de cada chaveiro)
var _ep := Vector3.ZERO
var _eq := Vector3.ZERO
func _encosta(p: Vector3, q: Vector3, O: Vector3, N: Vector3, off: float, dh: Vector3, h: float) -> void:
	var d := (p - O).dot(N) - off
	if d >= 0.0:
		_ep = p
		_eq = q
		return
	var v := p - q - dh
	var vn := v.dot(N)
	var vt := (v - N * vn) * exp(-ATRITO * h)
	p -= N * d
	_ep = p
	_eq = p - (dh + vt + N * maxf(vn, 0.0))
