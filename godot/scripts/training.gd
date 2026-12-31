## CAMPO DE TREINO (mapa separado, igual ao do jogo antigo, sem nenhum texto ensinando):
##  - arena de 80 m × 244 m com muros, talude de terra no fundo, bancada da linha de tiro com baias;
##  - ARSENAL (lojinha grátis): chegue perto do balcão e toque no botão para escolher fuzis,
##    submetralhadoras, escopetas, snipers, pistolas e itens (acessórios, kits, bebidas, granadas, capacete,
##    colete e mochila); a munição da bolsa é infinita no treino (o pente acaba e precisa recarregar);
##  - estande: alvos de metal a 10, 25, 50, 100, 150 e 200 m (caem quando atingidos e levantam sozinhos)
##    e um alvo que anda de um lado para o outro a 40 m; som de metal no acerto (mais agudo na cabeça);
##  - muretas e contêineres no campo para treinar cobertura;
##  - sem zona, sem bots, sem morrer. O botão de sair volta ao lobby.
##  - PORTA "VILA DE TREINO" no muro do lado: chegue perto e toque no botão da porta para ir para a Vila.
## VILA DE TREINO (zone = "vila"): vila murada de 100 m × 100 m com ruas, contêineres, casinhas, muretas
## e barreiras. É ONLINE (scripts/net.gd): todo mundo que estiver na Vila se vê e troca tiro; morreu, volta
## em 3 s. Tem a porta "CAMPO DE TREINO" para voltar.
extends Node3D

const HW := 40.0            # meia largura
const HD := 122.0           # da linha do meio até o muro da frente (atrás da linha de tiro)
const HB := 330.0           # da linha do meio até o muro do fundo (os alvos de 300 e 400 m: sniper com queda de bala)
const FL := 96.0            # linha de tiro (os alvos ficam para -Z)
const TH := 0.95            # altura das mesas
const KIOSK := Vector3(-12, 0, FL + 12)
const DIST := [10, 25, 50, 100, 150, 200, 300, 400]
const DZItems = preload("res://scripts/items.gd")
const DZModels = preload("res://scripts/models.gd")

var zone := "campo"
var player
var loot
var portal_pos := Vector3.ZERO      # onde fica a porta para o outro lugar
var spawns: Array = []
var _pmat: StandardMaterial3D
var targets: Array = []     # {g, piv, up, t, a, mov, ph, shapes}
var _snd := {}
var start := Vector3(0, 0.1, FL + 5)

func _mat(c: Color, rough := 0.85, metal := 0.0, tex: Texture2D = null, uv := Vector3.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if tex:
		m.albedo_texture = tex
		m.uv1_scale = uv
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

## caixa desenhada (e com colisão se "solid")
func _box(m: Material, a: Vector3, b: Vector3, solid := true, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = (b - a).abs()
	bm.material = m
	mi.mesh = bm
	(parent if parent else self).add_child(mi)
	mi.position = (a + b) * 0.5
	if solid:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bm.size
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

## textura de concreto com juntas (desenhada aqui, sem arquivo)
func _concrete() -> ImageTexture:
	var img := Image.create(256, 256, true, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	img.fill(Color8(155, 154, 147))
	for i in 3500:
		var v := rng.randf_range(0.47, 0.71)
		img.set_pixel(rng.randi() % 256, rng.randi() % 256, Color(v, v, v - 0.02))
	for k in range(0, 256, 64):
		for j in 256:
			img.set_pixel(k, j, Color8(110, 110, 106))
			img.set_pixel(j, k, Color8(110, 110, 106))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## desenho do alvo: anéis vermelhos no corpo de metal
func _target_tex() -> ImageTexture:
	var w := 128
	var h := 256
	var img := Image.create(w, h, true, Image.FORMAT_RGB8)
	img.fill(Color8(232, 228, 218))
	var c := Vector2(w * 0.5, h * 0.42)
	for e in [[52.0, Color8(192, 57, 43)], [38.0, Color8(232, 228, 218)], [24.0, Color8(192, 57, 43)], [11.0, Color8(232, 228, 218)]]:
		var r: float = e[0]
		for y in h:
			for x in w:
				if Vector2(x, y).distance_to(c) < r:
					img.set_pixel(x, y, e[1])
	for x in w:
		for t in 4:
			img.set_pixel(x, t, Color8(51, 51, 51))
			img.set_pixel(x, h - 1 - t, Color8(51, 51, 51))
	for y in h:
		for t in 4:
			img.set_pixel(t, y, Color8(51, 51, 51))
			img.set_pixel(w - 1 - t, y, Color8(51, 51, 51))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func build() -> void:
	add_to_group("explosivo")
	if zone == "vila":
		_build_vila()
		return
	var MW := _mat(Color8(185, 180, 168), 0.9)
	var MS := _mat(Color8(74, 79, 85), 0.5, 0.6)
	var MWD := _mat(Color8(122, 86, 54), 0.85)
	var MY := _mat(Color8(224, 176, 32), 0.6)
	var MR := _mat(Color8(154, 58, 42), 0.8)
	# chão de concreto
	var L := HD + HB
	var zc := (HD - HB) * 0.5
	var floor_m := _mat(Color8(142, 139, 132), 0.95, 0.0, _concrete(), Vector3((HW * 2 + 4) / 8.0, (L + 4) / 8.0, 1))
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HW * 2 + 4, L + 4)
	pm.material = floor_m
	fl.mesh = pm
	fl.position.z = zc
	add_child(fl)
	var fb := StaticBody3D.new()
	var fcs := CollisionShape3D.new()
	var fbs := BoxShape3D.new()
	fbs.size = Vector3(HW * 2 + 40, 1, L + 40)
	fcs.shape = fbs
	fcs.position = Vector3(0, -0.5, zc)
	fb.add_child(fcs)
	add_child(fb)
	# grama em volta (de cima do muro se vê o campo)
	var gr := MeshInstance3D.new()
	var gp := PlaneMesh.new()
	gp.size = Vector2(1200, 1200)
	gp.material = _mat(Color8(92, 120, 64), 1.0)
	gr.mesh = gp
	gr.position.y = -0.02
	add_child(gr)
	# muros (o do fundo mais alto) e talude de terra atrás dos alvos
	var W := 3.2
	_box(MW, Vector3(-HW - 0.3, 0, -HB), Vector3(-HW + 0.3, W, HD))
	_box(MW, Vector3(HW - 0.3, 0, -HB), Vector3(HW + 0.3, W, HD))
	_box(MW, Vector3(-HW, 0, HD - 0.3), Vector3(HW, W, HD + 0.3))
	_box(MW, Vector3(-HW, 0, -HB - 0.3), Vector3(HW, 8, -HB + 0.3))
	_box(_mat(Color8(122, 106, 76), 1.0), Vector3(-HW, 0, -HB + 0.3), Vector3(HW, 6, -HB + 6))
	# bancada da linha de tiro (dá para apoiar) com faixa amarela e as divisórias das baias
	_box(MWD, Vector3(-30, 0, FL - 0.3), Vector3(30, 1.0, FL + 0.5))
	_box(MY, Vector3(-30, 1.0, FL - 0.3), Vector3(30, 1.04, FL + 0.5), false)
	for x in range(-24, 25, 8):
		_box(MS, Vector3(x - 0.05, 1.04, FL + 0.3), Vector3(x + 0.05, 2.2, FL + 0.4), false)
	# ARSENAL (lojinha grátis atrás da linha): balcão, painel com o nome e armas expostas
	_kiosk(KIOSK, MS)
	# coberturas no campo: muretas (1,5 m como os muros do mapa: agachado atrás fica todo coberto) e contêineres
	for c in [[-26, 34, 6], [24, 60, 6], [-10, 80, 4], [28, 110, 8], [-28, 130, 6]]:
		var z: float = FL - c[1]
		var hw: float = c[2] * 0.5
		_box(MW, Vector3(c[0] - hw, 0, z - 0.4), Vector3(c[0] + hw, 1.5, z + 0.4))
	for c in [[-34, 70], [34, 95]]:
		var z2: float = FL - c[1]
		_box(MR, Vector3(c[0] - 1.22, 0, z2 - 3), Vector3(c[0] + 1.22, 2.6, z2 + 3))
	# alvos com as placas de distância no chão
	var tex := _target_tex()
	var MT := _mat(Color.WHITE, 0.5, 0.4, tex)
	var MH := _mat(Color8(232, 228, 218), 0.5, 0.4)
	for i in DIST.size():
		var x := -28.0 + i * 8.0
		_target(Vector3(x, 0, FL - DIST[i]), false, MS, MT, MH)
		_sign(Vector3(x, 0.03, FL - DIST[i] + 2.2), "%d m" % DIST[i])
		if DIST[i] >= 100:
			_board(Vector3(x, 0, FL - DIST[i]), "%d m" % DIST[i], MS)
	_target(Vector3(0, 0, FL - 40), true, MS, MT, MH)
	_sign(Vector3(-30, 0.03, FL - 38), "40 m")
	# porta para a Vila de Treino (muro da direita, perto das mesas)
	_portal(Vector3(HW - 1.2, 0, FL + 3), -PI * 0.5, "VILA DE TREINO")

## porta (portal): batentes escuros, vidro amarelo pulsando e a placa com o nome do lugar
func _portal(p: Vector3, ry: float, label: String) -> void:
	var g := Node3D.new()
	add_child(g)
	g.position = p
	g.rotation.y = ry
	var MF := _mat(Color8(42, 47, 53), 0.5, 0.6)
	for sx in [-1.0, 1.0]:
		_box(MF, Vector3(sx * 1.65 - 0.15, 0, -0.25), Vector3(sx * 1.65 + 0.15, 3.4, 0.25), true, g)
	_box(MF, Vector3(-1.8, 3.3, -0.25), Vector3(1.8, 3.7, 0.25), true, g)
	_pmat = StandardMaterial3D.new()
	_pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_pmat.albedo_color = Color(1.0, 0.79, 0.2, 0.55)
	var gl := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(3.0, 3.3)
	gl.mesh = qm
	gl.material_override = _pmat
	gl.position.y = 1.65
	g.add_child(gl)
	for side in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = label
		l.font = Game.font_title
		l.font_size = 64
		l.pixel_size = 0.006
		l.modulate = Color(1.0, 0.79, 0.2)
		l.outline_size = 10
		l.outline_modulate = Color(0.08, 0.09, 0.11)
		l.double_sided = false
		l.position = Vector3(0, 4.1, side * 0.27)
		l.rotation.y = 0.0 if side > 0 else PI
		g.add_child(l)
	portal_pos = g.global_transform * Vector3(0, 0, 0.8) if is_inside_tree() else p

func portal_near(p: Vector3) -> bool:
	return Vector2(p.x - portal_pos.x, p.z - portal_pos.z).length() < 2.6 and absf(p.y - portal_pos.y) < 2.0

# ---------------- VILA DE TREINO ----------------
const VW := 50.0
func _build_vila() -> void:
	var MW := _mat(Color8(169, 162, 148), 0.92)
	var MC := _mat(Color8(109, 106, 98), 0.8)
	var MY := _mat(Color8(224, 176, 32), 0.6)
	var MAS := _mat(Color8(60, 63, 67), 0.95)
	var floor_m := _mat(Color8(150, 146, 136), 0.95, 0.0, _concrete(), Vector3(VW * 2 / 8.0, VW * 2 / 8.0, 1))
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(VW * 2 + 4, VW * 2 + 4)
	pm.material = floor_m
	fl.mesh = pm
	add_child(fl)
	var fb := StaticBody3D.new()
	var fcs := CollisionShape3D.new()
	var fbs := BoxShape3D.new()
	fbs.size = Vector3(VW * 2 + 60, 1, VW * 2 + 60)
	fcs.shape = fbs
	fcs.position = Vector3(0, -0.5, 0)
	fb.add_child(fcs)
	add_child(fb)
	var gr := MeshInstance3D.new()
	var gp := PlaneMesh.new()
	gp.size = Vector2(1200, 1200)
	gp.material = _mat(Color8(92, 120, 64), 1.0)
	gr.mesh = gp
	gr.position.y = -0.02
	add_child(gr)
	# ruas em cruz com faixa no meio
	_box(MAS, Vector3(-4, 0, -VW), Vector3(4, 0.04, VW), false)
	_box(MAS, Vector3(-VW, 0, 8), Vector3(VW, 0.04, 15), false)
	for z in range(-46, 48, 6):
		if z > 4 and z < 18:
			continue
		_box(_mat(Color8(233, 228, 214), 0.7), Vector3(-0.12, 0.04, z), Vector3(0.12, 0.05, z + 2.6), false)
	# muro alto (10 m) com pilares e faixa amarela no pé
	var WH := 10.0
	for e in [[-VW, -VW, VW, -VW], [-VW, VW, VW, VW], [-VW, -VW, -VW, VW], [VW, -VW, VW, VW]]:
		var a := Vector3(minf(e[0], e[2]) - 0.3, 0, minf(e[1], e[3]) - 0.3)
		var b := Vector3(maxf(e[0], e[2]) + 0.3, WH, maxf(e[1], e[3]) + 0.3)
		_box(MW, a, b)
		_box(MC, a + Vector3(-0.15, WH, -0.15), b + Vector3(0.15, 0.4, 0.15), false)
		_box(MY, a + Vector3(-0.05, 0, -0.05), Vector3(b.x + 0.05, 0.5, b.z + 0.05), false)
	# contêineres (alguns empilhados), casinhas com porta, muretas e barreiras
	var cols := [Color8(154, 58, 42), Color8(47, 92, 140), Color8(70, 110, 64), Color8(196, 140, 40)]
	var ci := 0
	for c in [[-30, -30, 0], [-27, -30, 0], [-28.5, -30, 1], [30, -24, 1], [22, 30, 0], [-34, 34, 1], [34, 30, 0], [12, -12, 1], [-14, 26, 0]]:
		var rot: bool = c[2] == 1
		var sz := Vector3(6, 2.6, 2.44) if rot else Vector3(2.44, 2.6, 6)
		var base := Vector3(c[0], 0, c[1])
		_box(_mat(cols[ci % 4], 0.7, 0.3), base - Vector3(sz.x, 0, sz.z) * 0.5, base + Vector3(sz.x * 0.5, sz.y, sz.z * 0.5))
		ci += 1
	_box(_mat(cols[1], 0.7, 0.3), Vector3(-30.5, 2.6, -33), Vector3(-26.5, 5.2, -27))      # empilhado
	for h in [[-26, 2, 8, 6], [24, -2, 8, 6], [-8, -34, 6, 8]]:
		_hut(Vector3(h[0], 0, h[1]), h[2], h[3], MW, MC)
	for m in [[-16, -16, 6, 0], [18, 18, 6, 0], [-20, 40, 4, 1], [40, -6, 4, 1], [6, 36, 5, 0], [-40, -10, 5, 1], [0, -22, 6, 0]]:
		var w: float = m[2] * 0.5
		if m[3] == 0:
			_box(MW, Vector3(m[0] - w, 0, m[1] - 0.4), Vector3(m[0] + w, 1.5, m[1] + 0.4))
		else:
			_box(MW, Vector3(m[0] - 0.4, 0, m[1] - w), Vector3(m[0] + 0.4, 1.5, m[1] + w))
	spawns = [Vector3(0, 0.1, -40), Vector3(-20, 0.1, -40), Vector3(24, 0.1, -42), Vector3(44, 0.1, -28), Vector3(44, 0.1, 22),
		Vector3(0, 0.1, 46), Vector3(-44, 0.1, -44), Vector3(-44, 0.1, 14), Vector3(-24, 0.1, 6), Vector3(20, 0.1, 0),
		Vector3(-34, 0.1, 22), Vector3(-34, 0.1, -12)]
	start = spawns[randi() % spawns.size()]
	# porta para voltar ao Campo de Treino
	_portal(Vector3(-30, 0, VW - 1.2), PI, "CAMPO DE TREINO")

## casinha térrea com vão de porta e duas janelas abertas
func _hut(c: Vector3, w: float, d: float, MW: Material, MC: Material) -> void:
	var hw := w * 0.5
	var hd := d * 0.5
	var H := 3.0
	var t := 0.2
	# fundo e lados
	_box(MW, c + Vector3(-hw, 0, -hd), c + Vector3(hw, H, -hd + t))
	_box(MW, c + Vector3(-hw, 0, -hd), c + Vector3(-hw + t, H, hd))
	_box(MW, c + Vector3(hw - t, 0, -hd), c + Vector3(hw, H, hd))
	# frente com porta no meio e janelas
	_box(MW, c + Vector3(-hw, 0, hd - t), c + Vector3(-0.8, 1.0, hd))
	_box(MW, c + Vector3(0.8, 0, hd - t), c + Vector3(hw, 1.0, hd))
	_box(MW, c + Vector3(-hw, 2.1, hd - t), c + Vector3(hw, H, hd))
	_box(MW, c + Vector3(-hw, 1.0, hd - t), c + Vector3(-hw + 0.8, 2.1, hd))
	_box(MW, c + Vector3(hw - 0.8, 1.0, hd - t), c + Vector3(hw, 2.1, hd))
	_box(MW, c + Vector3(-1.8, 1.0, hd - t), c + Vector3(-0.8, 2.1, hd))
	_box(MW, c + Vector3(0.8, 1.0, hd - t), c + Vector3(1.8, 2.1, hd))
	_box(MC, c + Vector3(-hw - 0.3, H, -hd - 0.3), c + Vector3(hw + 0.3, H + 0.25, hd + 0.3))

func _sign(p: Vector3, txt: String) -> void:
	var l := Label3D.new()
	l.text = txt
	l.font = Game.font_title if Game.font_title else null
	l.font_size = 96
	l.pixel_size = 0.012
	l.modulate = Color(0.95, 0.95, 0.92)
	l.outline_size = 0
	l.rotation = Vector3(-PI * 0.5, 0, 0)
	l.position = p
	add_child(l)

## placa em pé do lado do alvo, virada para a linha de tiro (de longe, na luneta, dá para ler a distância)
func _board(p: Vector3, txt: String, MS: Material) -> void:
	_box(MS, p + Vector3(0.95, 0, -0.04), p + Vector3(1.03, 2.0, 0.04), false)
	_box(_mat(Color8(38, 40, 44), 0.8), p + Vector3(0.35, 2.0, -0.03), p + Vector3(1.65, 2.62, 0.03), false)
	var l := Label3D.new()
	l.text = txt
	l.font = Game.font_title if Game.font_title else null
	l.font_size = 96
	l.pixel_size = 0.0055
	l.modulate = Color(1.0, 0.86, 0.3)
	l.outline_size = 0
	l.position = p + Vector3(1.0, 2.31, 0.045)
	add_child(l)

func _target(p: Vector3, mov: bool, MS: Material, MT: Material, MH: Material) -> void:
	var g := Node3D.new()
	add_child(g)
	g.position = p
	_box(MS, Vector3(-0.45, 0, -0.25), Vector3(0.45, 0.25, 0.25), false, g)
	_box(MS, Vector3(-0.04, 0, -0.04), Vector3(0.04, 0.5, 0.04), false, g)
	var piv := Node3D.new()
	piv.position.y = 0.5
	g.add_child(piv)
	# corpo (o desenho olha para a linha de tiro) e cabeça redonda
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.52, 1.0, 0.04)
	body.mesh = bm
	body.material_override = MT
	body.position.y = 0.5
	piv.add_child(body)
	var head := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.15
	cm.bottom_radius = 0.15
	cm.height = 0.04
	head.mesh = cm
	head.material_override = MH
	head.rotation.x = PI * 0.5
	head.position.y = 1.18
	piv.add_child(head)
	var T := {"g": g, "piv": piv, "up": true, "t": 0.0, "a": 0.0, "mov": mov, "ph": 0.0, "shapes": []}
	for part in [[Vector3(0, 0.5, 0), false], [Vector3(0, 1.18, 0), true]]:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		if part[1]:
			var cy := CylinderShape3D.new()
			cy.radius = 0.155
			cy.height = 0.05
			cs.shape = cy
			cs.rotation.x = PI * 0.5
		else:
			var bs := BoxShape3D.new()
			bs.size = Vector3(0.52, 1.0, 0.06)
			cs.shape = bs
		sb.add_child(cs)
		sb.position = part[0]
		piv.add_child(sb)
		(T.shapes as Array).append(cs)
		sb.set_meta("on_shot", _on_shot.bind(T, part[1]))
		sb.set_meta("alvo", true)                       # a sniper mostra a distância quando derruba
	targets.append(T)

## acerto num alvo: cai para trás com o som de metal (mais agudo na cabeça)
func _on_shot(_p: Vector3, _d: Vector3, T: Dictionary, head: bool) -> void:
	if not T.up:
		return
	_knock(T, head)

func _knock(T: Dictionary, head: bool) -> void:
	T.up = false
	T.t = 0.0
	for cs in T.shapes:
		(cs as CollisionShape3D).set_deferred("disabled", true)
	var name := "alvo_cabeca" if head else "alvo_corpo"
	if not _snd.has(name):
		_snd[name] = load("res://assets/sfx/armas/%s.ogg" % name)
	var a := AudioStreamPlayer3D.new()
	a.stream = _snd[name]
	a.unit_size = 30.0
	a.max_distance = 400.0
	add_child(a)
	a.global_position = (T.g as Node3D).global_position + Vector3(0, 1.2, 0)
	a.play()
	a.finished.connect(a.queue_free)

## granada derruba os alvos perto
func on_blast(p: Vector3, R: float) -> void:
	for T in targets:
		if T.up and (T.g as Node3D).global_position.distance_to(p) < maxf(4.0, R):
			_knock(T, false)

## ARSENAL: balcão com tampo amarelo, painel escuro atrás com a placa e armas penduradas (enfeite)
func _kiosk(c: Vector3, MS: Material) -> void:
	var MK := _mat(Color8(42, 47, 53), 0.5, 0.6)
	var MY := _mat(Color8(255, 201, 51), 0.5)
	_box(MK, c + Vector3(-2.2, 0, -0.6), c + Vector3(2.2, 1.1, 0.6))
	_box(MY, c + Vector3(-2.25, 1.1, -0.65), c + Vector3(2.25, 1.16, 0.65), false)
	_box(MK, c + Vector3(-3.2, 0, 2.4), c + Vector3(3.2, 3.8, 2.6))
	_box(_mat(Color8(150, 156, 160), 0.8), c + Vector3(-3.0, 0.9, 2.34), c + Vector3(3.0, 2.7, 2.4), false)
	var l := Label3D.new()
	l.text = "ARSENAL"
	l.font = Game.font_title
	l.font_size = 96
	l.pixel_size = 0.01
	l.modulate = Color(1.0, 0.79, 0.2)
	l.outline_size = 12
	l.outline_modulate = Color(0.08, 0.09, 0.11)
	l.double_sided = false
	l.rotation.y = PI
	l.position = c + Vector3(0, 3.3, 2.38)
	add_child(l)
	var i := 0
	for w in ["rifle_assault_west", "shotgun_pump_east", "sniper_rifle_east", "smg_full_west", "pistol_full_west"]:
		var mi := MeshInstance3D.new()
		mi.mesh = DZModels.weapon(w)
		add_child(mi)
		var row: int = 0 if i < 3 else 1
		var col: float = (i - 1) * 1.9 if i < 3 else (i - 3.5) * 2.2
		mi.position = c + Vector3(col, 2.3 - row * 0.85, 2.28)
		mi.rotation = Vector3(0, PI * 0.5, 0)
		mi.scale = Vector3.ONE * 1.4
		i += 1

func near_kiosk(p: Vector3) -> bool:
	return zone == "campo" and Vector2(p.x - KIOSK.x, p.z - KIOSK.z).length() < 3.8

## o que o Arsenal dá (abas: fuzis, submetralhadoras, escopetas, snipers, pistolas, itens). Sem a luneta tática:
## ela é só do Clássico/Ranqueada
static func catalog(cat: String) -> Array:
	if cat == "item":
		return ["holo", "luneta2", "luneta3", "luneta4", "luneta6", "luneta8", "silenciador", "bandagem", "socorros", "energetico", "analgesico",
			"granada", "fumaca", "atordoante", "molotov", "capacete3", "colete3", "mochila3"]
	return DZItems.weapons_of(cat)

## pegar no Arsenal: arma vai para a mão (troca a do mesmo lugar); item vai para a mochila/corpo
func give(key: String) -> void:
	var inv = player.inv
	if DZItems.WEAPONS.has(key):
		var pistol: bool = DZItems.WEAPONS[key].kind == "pistol"
		var slot: int = 2
		if not pistol:
			var h: int = int(inv.hand)
			slot = 0 if inv.slots[0] == null else (1 if inv.slots[1] == null else (h if h == 0 or h == 1 else 0))
		inv.slots[slot] = {"id": key, "mag": int(DZItems.WEAPONS[key].mag), "att": {}}
		player._auto_attach()
		if inv.hand == slot:
			player.gun.refresh()
		else:
			player.gun.equip(slot)
		return
	var it: Dictionary = DZItems.ITEMS[key]
	match String(it.type):
		"helmet":
			inv.helmet = key
			inv.helmet_hp = float(it.hp)
		"vest":
			inv.vest = key
			inv.vest_hp = float(it.hp)
		"bag":
			inv.bag = int(it.lv)
		"att":
			if not player._try_attach(key):
				inv.add(key, 1)
		_:
			inv.add(key, 5 if key == "bandagem" else 1)
	player.gun.refresh()

func stock(l) -> void:
	loot = l

func ground(_x: float, _z: float, _from := 400.0) -> float:
	return 0.0

func _process(dt: float) -> void:
	for T in targets:
		var g: Node3D = T.g
		if T.mov:
			T.ph += dt * 0.45
			g.position.x = sin(T.ph) * 22.0
		if T.up:
			T.a = maxf(0.0, T.a - dt * 5.0)
		else:
			T.t += dt
			T.a = minf(1.0, T.a + dt * 7.0)
			if T.t > 2.5:
				T.up = true
				for cs in T.shapes:
					(cs as CollisionShape3D).set_deferred("disabled", false)
		(T.piv as Node3D).rotation.x = -T.a * 1.45
	if _pmat:
		_pmat.albedo_color.a = 0.45 + 0.2 * sin(Time.get_ticks_msec() / 220.0)
	if player and zone == "campo":
		player.hp = 100.0              # no Campo ninguém morre

