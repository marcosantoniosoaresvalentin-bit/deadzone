## CAIXA DO AIRDROP (o drop pedido no pager): o corpo, as duas meias-tampas, a luz que pisca e o corpo de colisão.
## Usada pela caixa que desce de paraquedas (supply.gd) e pela caixa que fica no chão com o loot (deathbox.gd, quando
## o nome da caixa é "AIRDROP"): as duas são o mesmo modelo, então a troca de uma pela outra no pouso não aparece.
## O modelo é feito em código: tools/build_airdrop.gd (malhas) e tools/make_airdrop_tex.py (texturas).
##  - montar(aberta): o nó pronto (base no chão, y = 0), com as tampas fechadas ou já abertas;
##  - abrir(nó): as tampas tombam para fora (alguém pegou o primeiro item da caixa: deathbox._touch, que roda em todos
##    os aparelhos quando a autoridade da caixa entrega o item — nada novo vai pela rede);
##  - a lente e o clarão da luz piscam sozinhos no shader (TIME): nenhum script roda por quadro para isso;
##  - colisao(): a caixa é sólida (jogador, veículo e bala param nela) em todos os aparelhos, mesmo sem estar desenhada.
extends RefCounted

const CORPO := "res://assets/items/airdrop_corpo.res"
const TAMPA := "res://assets/items/airdrop_tampa.res"
const LUZ := "res://assets/items/airdrop_luz.gdshader"
const BRILHO := "res://assets/items/airdrop_brilho.gdshader"
const TIROS = preload("res://scripts/tiros.gd")
const TAM := Vector3(1.30, 0.98, 1.00)      # caixa de colisão (base no chão, centro em y = TAM.y / 2)
const DOBRA := Vector2(0.96, 0.47)          # dobradiças das tampas: altura (y) e distância do meio da caixa (z)
const ENGATE := 1.02                        # altura das manilhas dos 4 cantos, onde as fitas do paraquedas prendem
const LENTE := Vector3(0.62, 1.0785, -0.38)   # centro da lente da luz (o clarão fica aí)
const ABRE := -2.90                         # tampa aberta (rad, no eixo da dobradiça): tomba para fora quase deitada (asas),
                                            # e o que tem dentro aparece também pelos lados compridos
const T_ABRE := 0.6                         # s de cada tampa caindo até a trava
const SOM_TRAVA := "res://assets/sfx/ui/caixa_trava.ogg"
const SOM_ABRE := "res://assets/sfx/ui/caixa_abre.ogg"
const SOM_CAI := "res://assets/sfx/ui/caixa_cai.ogg"

static var _corpo: Mesh
static var _tampa: Mesh
static var _luz: ShaderMaterial
static var _brilho: ShaderMaterial
static var _quad: QuadMesh
static var _forma: BoxShape3D

static func _carregar() -> void:
	if _corpo == null and ResourceLoader.exists(CORPO):
		_corpo = load(CORPO)
	if _tampa == null and ResourceLoader.exists(TAMPA):
		_tampa = load(TAMPA)

## a lente: um material só para todas as caixas (o shader pisca pelo relógio; todas piscam juntas)
static func luz_mat() -> ShaderMaterial:
	if _luz == null:
		_luz = ShaderMaterial.new()
		_luz.shader = load(LUZ)
	return _luz

## o clarão em volta da lente (de frente para a câmera, cresce com a distância para ainda aparecer de longe)
static func brilho_mat() -> ShaderMaterial:
	if _brilho == null:
		_brilho = ShaderMaterial.new()
		_brilho.shader = load(BRILHO)
	return _brilho

## o nó da caixa, base no chão. aberta = as tampas já tombadas (caixa que alguém já mexeu antes de ela aparecer aqui)
static func montar(aberta := false) -> Node3D:
	_carregar()
	var root := Node3D.new()
	root.name = "airdrop"
	var mi := MeshInstance3D.new()
	mi.name = "corpo"
	mi.mesh = _corpo
	if _corpo != null and _corpo.get_surface_count() > 1:
		mi.set_surface_override_material(1, luz_mat())
	root.add_child(mi)
	for i in 2:
		var t := MeshInstance3D.new()
		t.name = "tampa_a" if i == 0 else "tampa_b"
		t.mesh = _tampa
		t.transform = Transform3D(Basis(Vector3.UP, 0.0 if i == 0 else PI), Vector3(0, DOBRA.x, -DOBRA.y if i == 0 else DOBRA.y))
		if aberta:
			t.transform = t.transform * Transform3D(Basis(Vector3.RIGHT, ABRE), Vector3.ZERO)
		root.add_child(t)
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(0.55, 0.55)
	var fl := MeshInstance3D.new()
	fl.name = "brilho"
	fl.mesh = _quad
	fl.material_override = brilho_mat()
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl.extra_cull_margin = 4.0           # o shader vira o quadrado para a câmera e aumenta de longe
	fl.position = LENTE
	root.add_child(fl)
	root.set_meta("aberta", aberta)
	return root

## as tampas abrem para fora, uma logo depois da outra: a trava solta, a tampa sobe devagar, passa do em pé, cai
## acelerando e quica na trava da dobradiça. som = trava + dobradiça (só se a caixa estiver perto, o 3D cuida)
static func abrir(root: Node3D, som := true) -> void:
	if root == null or not is_instance_valid(root) or bool(root.get_meta("aberta", false)):
		return
	root.set_meta("aberta", true)
	for i in 2:
		var t := root.get_node_or_null(NodePath("tampa_a" if i == 0 else "tampa_b")) as Node3D
		if t == null:
			continue
		var base := t.transform
		if not root.is_inside_tree():
			t.transform = base * Transform3D(Basis(Vector3.RIGHT, ABRE), Vector3.ZERO)
			continue
		var gira := func(a: float) -> void:
			if is_instance_valid(t):
				t.transform = base * Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO)
		var tw := t.create_tween()
		tw.tween_interval(0.12 + 0.14 * i)
		tw.tween_method(gira, 0.0, ABRE * 1.06, T_ABRE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_method(gira, ABRE * 1.06, ABRE * 0.97, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_method(gira, ABRE * 0.97, ABRE, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if som and root.is_inside_tree():
		som_em(root, SOM_TRAVA, Vector3(0, 1.0, 0), -2.0, 0.0)
		som_em(root, SOM_ABRE, Vector3(0, 1.0, 0), -1.0, 0.12)

## som 3D preso na caixa (some sozinho quando acaba). atraso em segundos
static func som_em(pai: Node3D, caminho: String, onde: Vector3, vol := 0.0, atraso := 0.0) -> void:
	if pai == null or not is_instance_valid(pai) or not pai.is_inside_tree() or not ResourceLoader.exists(caminho):
		return
	var a := AudioStreamPlayer3D.new()
	a.stream = load(caminho)
	a.volume_db = vol
	a.unit_size = 7.0
	a.max_distance = 140.0
	a.bus = TIROS.bus_base()
	a.pitch_scale = randf_range(0.94, 1.04)
	a.position = onde
	pai.add_child(a)
	a.finished.connect(a.queue_free)
	if atraso > 0.0:
		pai.get_tree().create_timer(atraso).timeout.connect(func() -> void:
			if is_instance_valid(a):
				a.play())
	else:
		a.play()

## a caixa é sólida: corpo de colisão do tamanho dela na camada 1 (a mesma do cenário), sem procurar colisão sozinho
static func colisao(pai: Node, pos: Vector3, giro: float) -> StaticBody3D:
	if _forma == null:
		_forma = BoxShape3D.new()
		_forma.size = TAM
	var sb := StaticBody3D.new()
	sb.name = "airdrop_col"
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.set_meta("airdrop", true)
	var cs := CollisionShape3D.new()
	cs.shape = _forma
	cs.position = Vector3(0, TAM.y * 0.5, 0)
	sb.add_child(cs)
	pai.add_child(sb)
	sb.global_transform = Transform3D(Basis(Vector3.UP, giro), pos)
	return sb

## tampas abertas (as asas para fora dos lados compridos) também são sólidas: ninguém atravessa a tampa e a bala
## bate nela (som de metal, igual à caixa). As duas formas entram no mesmo corpo da colisão, uma vez por caixa
static var _forma_asa: BoxShape3D
static func colisao_tampas(sb) -> void:
	if not is_instance_valid(sb) or not (sb is StaticBody3D) or (sb as Node).has_node("asa_a"):
		return
	if _forma_asa == null:
		_forma_asa = BoxShape3D.new()
		_forma_asa.size = Vector3(1.18, 0.06, 0.49)       # a chapa da tampa (x ±0,59, espessura, 0,47 da dobradiça à borda)
	for i in 2:
		var cs := CollisionShape3D.new()
		cs.name = "asa_a" if i == 0 else "asa_b"
		cs.shape = _forma_asa
		cs.transform = Transform3D(Basis(Vector3.UP, 0.0 if i == 0 else PI), Vector3(0, DOBRA.x, -DOBRA.y if i == 0 else DOBRA.y)) \
			* Transform3D(Basis(Vector3.RIGHT, ABRE), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0.006, 0.225))
		(sb as Node).add_child(cs)

## Chão inclinado (morro): a caixa deita na rampa em vez de ficar nivelada com um lado enterrado e o outro no ar.
## 4 raios nos cantos (de 1,5 m acima a 1,5 m abaixo do ponto do pouso) dão o plano do chão embaixo dela; a
## inclinação fica limitada a INCL_MAX (rampa mais forte: a caixa fica no limite). Algum canto sem chão (terreno
## longe que ainda não tem colisão, beirada): Vector3.ZERO, e quem chamou deixa nivelada e tenta de novo mais perto.
## Mesma conta no pouso (supply.gd) e na caixa do chão (deathbox.gd): a troca de uma pela outra não mexe a caixa.
const INCL_MAX := 0.35                      # rad (~20 graus)
const CANTOS: Array[Vector2] = [Vector2(-0.55, -0.42), Vector2(0.55, -0.42), Vector2(0.55, 0.42), Vector2(-0.55, 0.42)]
static func chao_normal(space: PhysicsDirectSpaceState3D, pos: Vector3, giro: float, ex: Array = []) -> Vector3:
	if space == null:
		return Vector3.ZERO
	var b := Basis(Vector3.UP, giro)
	var hs: Array[Vector3] = []
	var tira: Array[RID] = []
	for r in ex:
		tira.append(r)
	for c in CANTOS:
		var p := pos + b * Vector3(c.x, 0.0, c.y)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p - Vector3(0, 1.5, 0), 1)
		var h := {}
		for k in 3:                   # outra caixa de drop (ou a colisão desta) no caminho não é chão
			q.exclude = tira
			h = space.intersect_ray(q)
			if h.is_empty() or not (h.collider is Object) or not (h.collider as Object).has_meta("airdrop"):
				break
			tira.append(h.rid)
		if h.is_empty():
			return Vector3.ZERO
		hs.append(h.position)
	var n := (hs[2] - hs[0]).cross(hs[3] - hs[1])
	if n.length_squared() < 1e-6:
		return Vector3.ZERO
	n = n.normalized()
	if n.y < 0.0:
		n = -n
	var ang := n.angle_to(Vector3.UP)
	if ang > INCL_MAX:
		n = Vector3.UP.rotated(Vector3.UP.cross(n).normalized(), INCL_MAX)
	return n

## a base (giro + inclinação) da caixa no chão com essa normal (ZERO = nivelada)
static func base_no_chao(n: Vector3, giro: float) -> Basis:
	if n == Vector3.ZERO or n.angle_to(Vector3.UP) < 0.004:
		return Basis(Vector3.UP, giro)
	return Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, giro)

## para o aquecer.gd montar os shaders na tela de carregamento: o material da caixa (corpo e tampa), a lente e o clarão
static func aquecer_mats() -> Array:
	_carregar()
	var out: Array = []
	for me in [_corpo, _tampa]:
		if me != null:
			for i in (me as Mesh).get_surface_count():
				var m := (me as Mesh).surface_get_material(i)
				if m != null and not out.has(m):
					out.append(m)
	out.append(luz_mat())
	out.append(brilho_mat())
	return out
