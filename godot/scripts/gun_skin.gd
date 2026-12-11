## SKINS DE ARMA: visual novo de uma arma. A arma continua a mesma (dano, recuo, pente e miras na mesma linha).
##  - Loja (aba ARMAS): compra com Moedas DZ e fica para sempre (Game.profile.gun_skins).
##  - Passe de batalha (tipo "arma"): vai para Game.profile.bp_items com "exp" = até quando vale (some uns dias
##    depois de coletar). Comprar na loja depois deixa para sempre.
##  - Equipada por arma em Game.profile.gun_skin {arma: skin}; vencida, a arma volta ao normal sozinha.
##  - O relógio não anda para trás: guarda a maior hora já vista (Game.profile.clk), então atrasar a hora do celular
##    não estica a skin temporária.
##  - "fx": efeito preso na arma (FX: "fogo" = chamas da M4 LABAREDA, "neve" = flocos e névoa fria da KAR98 GLACIAL);
##    "mira": mira especial (MIRAS) quando mira sem luneta, no ponto mira_pos do modelo.
extends RefCounted

const DZModels = preload("res://scripts/models.gd")
const DZItems = preload("res://scripts/items.gd")

## efeitos das skins: shader, texturas e o que muda mirando (uniforme: [sem mirar, mirando])
const FX := {
	"fogo": {"shader": preload("res://assets/weapons/m4lab_fogo.gdshader"), "tex": {"tex_t": "res://assets/weapons/m4lab_t.png"},
		"aim": {"altura": [1.0, 0.8], "largura": [1.0, 0.42], "abre": [0.0, 0.4], "forca": [1.0, 0.65]}},
	"neve": {"shader": preload("res://assets/weapons/kar98gelo_neve.gdshader"),
		"tex": {"tex": "res://assets/weapons/kar98gelo_neve.png", "tex_t": "res://assets/weapons/kar98gelo_t.png"},
		"aim": {"forca": [1.0, 0.6], "tam": [1.0, 0.7], "nevoa": [1.0, 0.2]}},
}
## miras especiais: shader e texturas
const MIRAS := {
	"brasa": {"shader": preload("res://assets/weapons/m4lab_mira.gdshader"), "tex": "res://assets/weapons/m4lab_mira.png",
		"tex_t": "res://assets/weapons/m4lab_t.png"},
	"floco": {"shader": preload("res://assets/weapons/kar98gelo_mira.gdshader"), "tex": "res://assets/weapons/kar98gelo_mira.png",
		"tex_t": "res://assets/weapons/kar98gelo_t.png"},
}

const SKINS := {
	"m4_labareda": {"w": "rifle_assault_west", "name": "M4 LABAREDA", "rar": "lendario", "dz": 1800, "bp": "s1_ar_m4_labareda",
		"days": 10, "mesh": "res://assets/weapons/m4lab.res", "mesh_f": "res://assets/weapons/m4lab_f.res",
		"icon": "res://assets/ui/armas/m4_labareda.png", "fx": "fogo", "mira": "brasa",
		"mira_pos": Vector3(0.0, 0.066, -0.282), "mira_size": 0.09,
		"desc": "M4 forjada no fogo: obsidiana com ouro, chamas pintadas e rachaduras de lava acesas. Solta fogo pelos vãos e pela coroa do cano. Mirando sem luneta, aparece a mira especial Coroa de Brasa."},
	"kar98_glacial": {"w": "sniper_bolt_west", "name": "KAR98 GLACIAL", "rar": "lendario", "dz": 1800,
		"mesh": "res://assets/weapons/kar98gelo.res", "mesh_f": "res://assets/weapons/kar98gelo_f.res",
		"icon": "res://assets/ui/armas/kar98_glacial.png", "fx": "neve", "mira": "floco",
		"mira_pos": Vector3(0.0, 0.0336, -0.5445), "mira_size": 0.076,
		"desc": "Kar98 talhada no gelo eterno: coronha de gelo com veios de água que correm acesos por dentro, espinhos de cristal e o aço coberto de geada. Solta flocos de neve e névoa fria. Mirando sem luneta, aparece a mira especial Floco Polar em cima da coroa de gelo do cano."},
}

static var _meshes := {}
static var _fx_mesh := {}
static var _fx_mats := {}

# ---------------- posse ----------------
## hora atual que nunca volta (atrasar o relógio do celular não devolve tempo de skin)
static func now() -> int:
	var t := int(Time.get_unix_time_from_system())
	var c := int(Game.profile.get("clk", 0))
	if t > c:
		Game.profile["clk"] = t
		return t
	return c

static func info(id: String) -> Dictionary:
	return SKINS.get(id, {})

static func bought(id: String) -> bool:
	var L = Game.profile.get("gun_skins", [])
	return L is Array and (L as Array).has(id)

## até quando vale a skin ganha no passe (0 = não tem)
static func temp_until(id: String) -> int:
	var bp := String(info(id).get("bp", ""))
	if bp == "":
		return 0
	var best := 0
	var B = Game.profile.get("bp_items", [])
	if B is Array:
		for b in B:
			if b is Dictionary and String((b as Dictionary).get("id", "")) == bp:
				best = maxi(best, int((b as Dictionary).get("exp", 0)))
	return best

static func owned(id: String) -> bool:
	return SKINS.has(id) and (bought(id) or temp_until(id) > now())

## segundos até a skin temporária sumir (0 = para sempre, ou não tem)
static func left(id: String) -> int:
	if bought(id):
		return 0
	return maxi(0, temp_until(id) - now())

static func left_text(id: String) -> String:
	var s := left(id)
	if s >= 86400:
		return "%dD %dH" % [s / 86400, (s % 86400) / 3600]
	return "%dH %02dMIN" % [s / 3600, (s % 3600) / 60]

## skins da arma w
static func for_weapon(w: String) -> Array:
	var out := []
	for k in SKINS:
		if String(SKINS[k].w) == w:
			out.append(k)
	return out

## skin equipada na arma w ("" = a normal); se venceu, sai sozinha
static func equipped(w: String) -> String:
	var E = Game.profile.get("gun_skin", {})
	if not (E is Dictionary):
		return ""
	var id := String((E as Dictionary).get(w, ""))
	if id == "":
		return ""
	if not owned(id) or String(SKINS[id].w) != w:
		(E as Dictionary).erase(w)
		Game.save()
		return ""
	return id

static func equip(w: String, id: String) -> void:
	var E = Game.profile.get("gun_skin", {})
	if not (E is Dictionary):
		E = {}
	if id == "":
		(E as Dictionary).erase(w)
	else:
		(E as Dictionary)[w] = id
	Game.profile["gun_skin"] = E
	Game.save()

## compra na loja (para sempre) e já equipa
static func buy(id: String) -> bool:
	var it := info(id)
	if it.is_empty() or bought(id):
		return false
	var P: Dictionary = Game.profile
	if int(P.get("dz", 0)) < int(it.dz):
		return false
	P["dz"] = int(P.get("dz", 0)) - int(it.dz)
	var L = P.get("gun_skins", [])
	if not (L is Array):
		L = []
	(L as Array).append(id)
	P["gun_skins"] = L
	equip(String(it.w), id)
	return true

## item "arma" coletado no passe (battle_pass.gd): marca até quando vale e equipa se a arma estiver sem skin
static func on_claim(entry: Dictionary) -> void:
	for k in SKINS:
		if String(SKINS[k].get("bp", "")) != String(entry.get("id", "")):
			continue
		entry["exp"] = now() + int(SKINS[k].get("days", 10)) * 86400
		var E = Game.profile.get("gun_skin", {})
		if not (E is Dictionary):
			E = {}
		var w := String(SKINS[k].w)
		if String((E as Dictionary).get(w, "")) == "" or not owned(String((E as Dictionary).get(w, ""))):
			(E as Dictionary)[w] = k
		Game.profile["gun_skin"] = E

## skin ligada a um item do passe ("" = nenhuma) e o ícone dela
static func by_bp(bp: String) -> String:
	for k in SKINS:
		if String(SKINS[k].get("bp", "")) == bp:
			return k
	return ""

static func bp_icon(bp: String) -> String:
	var k := by_bp(bp)
	return String(SKINS[k].icon) if k != "" else ""

# ---------------- visual ----------------
## modelo da arma com a skin (irons = sem luneta: com o braseiro da mira especial)
static func mesh(id: String, irons := true) -> Mesh:
	var it := info(id)
	var path := String(it.mesh if irons else it.mesh_f)
	if not _meshes.has(path):
		_meshes[path] = load(path)
	return _meshes[path]

## modelo da arma w para mostrar (skin se for dela, senão a normal)
static func weapon_mesh(w: String, id: String, irons := true) -> Mesh:
	if id != "" and SKINS.has(id) and String(SKINS[id].w) == w:
		return mesh(id, irons)
	return DZModels.weapon(w, irons)

## arma sozinha na vitrine (tela ARMAS, ícone): material próprio com os cristais da soleira à mostra. Na mão o shader
## recolhe eles para dentro da coronha (a soleira entra no peito; kar98gelo.gdshader, "coronha")
static func showcase(mi: MeshInstance3D) -> void:
	var m: Material = mi.mesh.surface_get_material(0) if mi.mesh else null
	mi.material_override = null
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		for u in (m as ShaderMaterial).shader.get_shader_uniform_list():
			if String(u.name) == "coronha":
				var d := (m as ShaderMaterial).duplicate() as ShaderMaterial
				d.set_shader_parameter("coronha", 1.0)
				mi.material_override = d
				return

## efeito preso na arma (filho do modelo: chamas e brasas, ou flocos de neve e névoa); local = do jogador desta tela
## (material próprio: o efeito diminui quando ele mira e o da mira especial some com luneta, "brasa"); vitrine = a arma
## sozinha (a neve sai também dos cristais da soleira, que na mão ficam recolhidos)
static func fx(id: String, local := false, vitrine := false) -> MeshInstance3D:
	var k := String(info(id).get("fx", ""))
	if not FX.has(k):
		return null
	if not _fx_mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = FX[k].shader
		for u in FX[k].tex:
			m.set_shader_parameter(u, load(String(FX[k].tex[u])))
		_fx_mats[k] = m
	var mi := MeshInstance3D.new()
	mi.name = "EfeitoSkin"
	mi.mesh = _neve_build(id, vitrine) if k == "neve" else _fx_build(id)
	mi.set_meta("fx", k)
	mi.extra_cull_margin = 0.3
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = (_fx_mats[k] as ShaderMaterial).duplicate() if local else _fx_mats[k]
	return mi

## efeito mirando (s: 0 = sem mirar, 1 = mirando; só no material próprio do jogador desta tela). Fogo: as chamas ficam
## línguas finas de pé (largura cai mais que a altura) e mais fracas, para não tapar a mira nem virar faixa deitada.
## Neve: flocos menores e mais fracos, quase sem névoa
static func fx_aim(mi: MeshInstance3D, s: float) -> void:
	var m := mi.material_override as ShaderMaterial
	var A: Dictionary = (FX.get(String(mi.get_meta("fx", "")), {}) as Dictionary).get("aim", {})
	for u in A:
		m.set_shader_parameter(u, lerpf(float(A[u][0]), float(A[u][1]), s))

## mira especial: holografia na linha de mira, em cima do braseiro ou da coroa de gelo (só do jogador desta tela)
static func reticle(id: String) -> MeshInstance3D:
	var it := info(id)
	var k := String(it.get("mira", ""))
	if not MIRAS.has(k):
		return null
	var mi := MeshInstance3D.new()
	mi.name = "MiraSkin"
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * float(it.get("mira_size", 0.09))
	mi.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = MIRAS[k].shader
	m.set_shader_parameter("tex", load(String(MIRAS[k].tex)))
	m.set_shader_parameter("tex_t", load(String(MIRAS[k].tex_t)))
	m.render_priority = 10
	mi.material_override = m
	mi.position = it.get("mira_pos", Vector3.ZERO)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi

## começo da partida: desenha cada skin (e a holográfica) uma vez, minúscula, na frente da câmera (meio segundo). Assim o
## celular monta os shaders no carregamento, e não na hora em que alguém aparece com ela no meio de uma briga.
static func warm(host: Node) -> void:
	if not host.is_inside_tree():
		return
	var cam := host.get_viewport().get_camera_3d()
	if cam == null:
		return
	for id in SKINS:
		var n := Node3D.new()
		n.name = "AquecerSkin"
		n.position = Vector3(0, 0, -0.6)
		n.scale = Vector3.ONE * 0.0004
		var a := MeshInstance3D.new()
		a.mesh = mesh(id, true)
		a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(a)
		var f := fx(id)
		if f:
			a.add_child(f)
		var r := reticle(id)
		if r:
			r.visible = true
			a.add_child(r)
		cam.add_child(n)
		cam.get_tree().create_timer(0.5).timeout.connect(n.queue_free)
	# holográfica 1x: o vidro e o retículo têm shaders próprios (montados aqui, não na primeira vez que alguém mira)
	var h := MeshInstance3D.new()
	h.name = "AquecerHolo"
	h.mesh = DZModels.item("holo")
	h.position = Vector3(0, 0, -0.6)
	h.scale = Vector3.ONE * 0.0004
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(h)
	cam.get_tree().create_timer(0.5).timeout.connect(h.queue_free)

## arma na mão de outro jogador: modelo da skin (se for daquela arma) e o efeito dela
static func apply_remote(hand: MeshInstance3D, w: String, id: String) -> void:
	var ok := id != "" and SKINS.has(id) and String(SKINS[id].w) == w
	hand.mesh = weapon_mesh(w, id if ok else "") if DZItems.WEAPONS.has(w) else null
	var old := hand.get_node_or_null("EfeitoSkin")
	if old:
		old.name = "EfeitoVelho"
		old.queue_free()
	if ok and hand.mesh != null:
		var f := fx(id)
		if f:
			f.layers = hand.layers
			hand.add_child(f)

static func _d2m(x: float, y: float, s: float) -> Vector3:
	return Vector3(s, y, -(x - 14.0)) * 0.01

## malha das chamas: um quadrado por chama (todos os cantos no ponto da arma; o shader abre virado para a câmera)
static func _fx_build(id: String) -> ArrayMesh:
	if _fx_mesh.has(id):
		return _fx_mesh[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	var L := []          # [ponto, largura, altura, fase, tipo, subida]
	# saindo dos lados do guarda-mão, uma encostada na outra (mais altas perto do cano)
	for sd in [-1.0, 1.0]:
		for k in 6:
			var f := float(k) / 5.0
			L.append([_d2m(22.5 + float(k) * 4.5 + rng.randf_range(-0.6, 0.6), 0.1, 2.2 * sd), (4.0 + 1.2 * f) * 0.01,
				(2.6 + 2.2 * f) * 0.01 * rng.randf_range(0.85, 1.15), rng.randf(), 0.0, 0.0])
	# coroa do cano
	L.append([_d2m(57.3, 0.9, 0.0), 0.03, 0.042, rng.randf(), 0.0, 0.0])
	L.append([_d2m(56.6, 0.0, 1.0), 0.026, 0.034, rng.randf(), 0.0, 0.0])
	L.append([_d2m(56.6, 0.0, -1.0), 0.026, 0.034, rng.randf(), 0.0, 0.0])
	# brasas do braseiro da mira
	L.append([_d2m(41.95, 4.3, 0.25), 0.02, 0.026, rng.randf(), 0.5, 0.0])
	L.append([_d2m(42.45, 4.3, -0.2), 0.018, 0.022, rng.randf(), 0.5, 0.0])
	# fagulhas subindo
	for k in 16:
		var x := rng.randf_range(20.0, 48.0) if k < 12 else rng.randf_range(53.0, 58.0)
		L.append([_d2m(x, rng.randf_range(-0.5, 2.0), rng.randf_range(-2.0, 2.0)), rng.randf_range(0.0035, 0.0055), 0.0, rng.randf(), 1.0, rng.randf_range(0.5, 1.0)])
	var V := PackedVector3Array()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	for e in L:
		var b := V.size()
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			V.append(e[0])
			U.append(c)
			U2.append(Vector2(float(e[1]), float(e[2])))
			# alfa = lado da arma (0 esquerda, 0,5 meio, 1 direita): mirando, a chama abre para o lado dela
			C.append(Color(float(e[3]), float(e[4]), float(e[5]), clampf(0.5 + (e[0] as Vector3).x / 0.044, 0.0, 1.0)))
		I.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_fx_mesh[id] = am
	return am

## ponto do desenho da Kar98 (cm: x da soleira para a frente, y para cima, s para a direita) no modelo (tools/build_kar98.gd)
static func _k2m(x: float, y: float, s: float) -> Vector3:
	return Vector3(s, y, -(x - 54.0)) * 0.01

## malha da neve da KAR98 GLACIAL: um quadrado por floco (todos os cantos no ponto da arma; o shader solta o floco para
## fora e para baixo, girando, e faz a névoa fria escorrer). COLOR = fase, tipo (floco 0..0,75 ou névoa 1), quanto sai
## para fora, lado da arma; UV2 = tamanho e queda (m), queda negativa = da coroa da mira (some com luneta).
## vitrine = a arma sozinha: também dos cristais da soleira (na mão ela fica no peito e eles recolhidos)
static func _neve_build(id: String, vitrine := false) -> ArrayMesh:
	var ck := id + ("|v" if vitrine else "")
	if _fx_mesh.has(ck):
		return _fx_mesh[ck]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9811
	var L := []          # [ponto, tamanho, queda, fase, tipo, para fora, lado]
	# regiões dos espinhos: [x0, x1, y0, y1, s, flocos, coroa]
	var R := [[66.0, 81.0, -7.0, -4.5, 1.0, 5, false], [64.0, 80.0, -3.2, -1.2, 2.7, 4, false], [82.5, 93.0, -5.0, -2.5, 2.2, 3, false],
		[108.0, 109.2, 2.4, 3.4, 1.0, 3, true]]
	if vitrine:
		R.append_array([[1.0, 12.0, -0.5, 3.5, 1.3, 6, false], [5.0, 16.0, -17.5, -13.5, 1.0, 4, false], [3.0, 15.0, -12.0, -5.0, 2.7, 4, false]])
	for r in R:
		for k in int(r[5]):
			var sd := 1.0 if k % 2 == 0 else -1.0
			var s := float(r[4]) * rng.randf_range(0.6, 1.0) * sd
			var crown := bool(r[6])
			var fall := rng.randf_range(0.08, 0.15) * (0.6 if crown else 1.0)
			L.append([_k2m(rng.randf_range(float(r[0]), float(r[1])), rng.randf_range(float(r[2]), float(r[3])), s),
				rng.randf_range(0.011, 0.017) * (0.8 if crown else 1.0), -fall if crown else fall, rng.randf(), float(rng.randi_range(0, 3)) * 0.25,
				rng.randf_range(0.35, 1.0), 0.5 + 0.5 * sd])
	# névoa fria escorrendo embaixo dos espinhos e da coroa
	for e in [[70.0, -5.2, 0.065, 0.09, false], [77.5, -4.8, 0.055, 0.08, false], [10.5, -15.8, 0.07, 0.1, false], [4.0, 1.8, 0.06, 0.07, false],
			[88.5, -4.2, 0.05, 0.07, false], [108.6, 2.0, 0.035, 0.05, true]]:
		if float(e[0]) < 22.0 and not vitrine:
			continue
		var fall := float(e[3])
		L.append([_k2m(float(e[0]), float(e[1]), 0.0), float(e[2]), -fall if bool(e[4]) else fall, rng.randf(), 1.0, 0.0, 0.5])
	var V := PackedVector3Array()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	for e in L:
		var b := V.size()
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			V.append(e[0])
			U.append(c)
			U2.append(Vector2(float(e[1]), float(e[2])))
			C.append(Color(float(e[3]), float(e[4]), float(e[5]), float(e[6])))
		I.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_fx_mesh[ck] = am
	return am
