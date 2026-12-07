## Modelos 3D das armas e dos itens (para o chão, a mão, as costas e as fotos da lista).
## Cada modelo vira UMA malha (uma parte por material): pouco desenho por item no chão.
##  - Armas: os 20 modelos reais com materiais de metal, polímero e madeira (o modelo vem quase preto e fosco).
##  - Munição: caixa de papelão aberta com os cartuchos em pé (cartucho do Kenney, CC0), cor e tamanho
##    por calibre; calibre 12 com cartuchos vermelhos.
##  - Granadas (Kenney, CC0) com cores militares; kits de cura, bebidas, capacete e colete feitos aqui;
##    mochila (modelo do jogo); lunetas e silenciador (Quaternius, CC0); mira holográfica feita aqui.
extends RefCounted

const DZItems = preload("res://scripts/items.gd")
static var _cache := {}
static var no_baked := false     # a ferramenta que monta os prontos (tools/bake_models.gd) liga isto

## modelo já montado no computador (assets/baked): carregar é rápido; montar no celular travava
static func _baked(nm: String) -> ArrayMesh:
	if no_baked:
		return null
	var p := "res://assets/baked/%s.res" % nm
	return load(p) as ArrayMesh if ResourceLoader.exists(p) else null
static var _mats := {}

static func _mat(c: Color, metal: float, rough: float, emit := Color(0, 0, 0)) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s" % [c.to_html(), metal, rough, emit.to_html()]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if emit != Color(0, 0, 0):
		m.emission_enabled = true
		m.emission = emit
	_mats[key] = m
	return m

## materiais das armas pelo nome que vem no modelo
static func _gun_mat(m: Material) -> Material:
	var n := (m.resource_name if m else "").replace("M_PCL_Flat_", "")
	match n:
		"Black": return _mat(Color("1d1f22"), 0.55, 0.42)
		"Black_Lighter": return _mat(Color("2a2d31"), 0.45, 0.5)
		"Grey_Darker": return _mat(Color("35393e"), 0.35, 0.55)
		"Grey_Dark": return _mat(Color("464b51"), 0.6, 0.36)
		"Grey_Light": return _mat(Color("6c7177"), 0.7, 0.32)
		"Grey_Lighter": return _mat(Color("9da2a8"), 0.85, 0.25)
		"White": return _mat(Color("d6d6d2"), 0.1, 0.6)
		"Red.Brick": return _mat(Color("7a3b22"), 0.05, 0.55)
		"Brown.Chestnut": return _mat(Color("5e3c24"), 0.05, 0.58)
		"Brown.Bole": return _mat(Color("4c2c1a"), 0.05, 0.6)
		"Red.Rosewood": return _mat(Color("5c2016"), 0.05, 0.55)
		"Yellow.Brass": return _mat(Color("b08a3a"), 0.85, 0.3)
	return _mat(Color("1d1f22"), 0.55, 0.42)

static func _xform(n: Node, root: Node) -> Transform3D:
	var tr := Transform3D.IDENTITY
	var x: Node = n
	while x != null and x != root:
		if x is Node3D:
			tr = (x as Node3D).transform * tr
		x = x.get_parent()
	return tr

## junta todas as malhas de uma cena numa só (uma parte por material); "fix" troca os materiais
static func merge(root: Node, fix: Callable = Callable(), extra := Transform3D.IDENTITY) -> ArrayMesh:
	var groups := {}
	var order := []
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		var tr := extra * _xform(mi, root)
		for s in m.get_surface_count():
			var mat: Material = (mi as MeshInstance3D).get_active_material(s)
			if fix.is_valid():
				mat = fix.call(mat)
			if not groups.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[mat] = st
				order.append(mat)
			(groups[mat] as SurfaceTool).append_from(m, s, tr)
	var out := ArrayMesh.new()
	for mat in order:
		var st: SurfaceTool = groups[mat]
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out

static func _scene(path: String) -> Node:
	var ps: PackedScene = load(path)
	return ps.instantiate() if ps else Node3D.new()

## armas com modelo próprio do Deadzone (texturizado): id da arma -> arquivo
const OWN_GUNS := {"rifle_assault_west": "m4a1_dz"}
## miras de ferro do modelo próprio que se rebatem com mira acoplada: [y mínimo, z0, z1, z0, z1...] (m)
const OWN_CUT := {"rifle_assault_west": [0.047, 0.045, 0.11, -0.29, -0.232]}

## metal fosco com granulado (assets/weapons/gun_metal.gdshader) usando as texturas do próprio modelo
static func _own_mat(m: Material) -> Material:
	if not (m is BaseMaterial3D):
		return m
	var b: BaseMaterial3D = m
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/weapons/gun_metal.gdshader")
	sm.set_shader_parameter("tex_cor", b.albedo_texture)
	sm.set_shader_parameter("tex_orm", b.roughness_texture if b.roughness_texture else b.metallic_texture)
	sm.set_shader_parameter("tex_rel", b.normal_texture)
	return sm

## tira os triângulos acima de y nas faixas de z (miras rebatidas)
static func _cut(src: ArrayMesh, c: Array) -> ArrayMesh:
	if c.is_empty():
		return src
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var a := src.surface_get_arrays(si)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for t in range(0, I.size(), 3):
			var drop := true
			for j in 3:
				var v := V[I[t + j]]
				var inz := false
				for w in range(1, c.size(), 2):
					if v.z >= float(c[w]) and v.z <= float(c[w + 1]):
						inz = true
				if v.y < float(c[0]) or not inz:
					drop = false
			if not drop:
				keep.append(I[t]); keep.append(I[t + 1]); keep.append(I[t + 2])
		a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(si, src.surface_get_material(si))
	return out
## miras de ferro das armas da coleção (medidas no perfil de cima de cada modelo, cm): [alça x, massa x, topo y].
## A mira modelada de cada uma já fica na mesma altura; por cima vão as peças exatas (anel/entalhe e poste)
## com a linha de mira um pouco acima do topo original (o desenho original não tampa o furo)
const SIGHTS := {
	"rifle_assault_east": [-12, 28, 7.3], "rifle_battle_west": [-11, 30, 10.1], "rifle_battle_east": [-14, 23, 7.8],
	"smg_full_west": [-12, 18, 6.8], "smg_full_east": [-10, 19, 7.4], "smg_compact_east": [-13, 16.5, 6.2],
	"smg_compact_west": [-6, 15, 4.2], "shotgun_pump_east": [-9, 46, 7.3], "shotgun_pump_west": [-2, 27, 5.3],
	"shotgun_auto_east": [-11, 26, 9.8], "shotgun_auto_west": [-15, 28, 11.5], "pistol_compact_east": [-3, 10, 3.5],
	"pistol_compact_west": [-3, 10, 4.2], "pistol_full_east": [-6, 11, 3.8], "pistol_full_west": [-3, 13, 3.9],
	"sniper_rifle_west": [-11, 39, 10.3], "sniper_rifle_east": [-18, 31, 7.2], "sniper_material_west": [-24, 37, 10.8],
	"sniper_material_east": [-8.5, 27, 7.5]}

## linha da mira de ferro no espaço do modelo (cano para -Z): {"rear": olho na abertura, "front": ponta da massa}
static func sight_line(id: String) -> Dictionary:
	const DZItems = preload("res://scripts/items.gd")
	var W: Dictionary = DZItems.WEAPONS.get(id, {})
	if W.has("SR"):
		return {"rear": Vector3(0, float(W.SR[1]) / 100.0, -float(W.SR[0]) / 100.0),
			"front": Vector3(0, float(W.SF[1]) / 100.0, -float(W.SF[0]) / 100.0), "notch": false}
	if not SIGHTS.has(id):
		return {}
	var S: Array = SIGHTS[id]
	var notch := String(W.get("kind", "")) == "pistol"
	var y := (float(S[2]) + (0.25 if notch else 0.6)) / 100.0
	return {"rear": Vector3(0, y, -float(S[0]) / 100.0), "front": Vector3(0, y, -float(S[1]) / 100.0), "notch": notch,
		"base": float(S[2]) / 100.0}

## arma (cano para -Z, tamanho real, origem do modelo)
## irons = false: sem as miras de ferro (rebatidas quando há uma mira acoplada)
static func weapon(id: String, irons := true) -> ArrayMesh:
	var k := "w:" + id
	if not irons:
		weapon(id)
		return _cache.get("w0:" + id, _cache[k])
	if not _cache.has(k):
		var bk := _baked("w_" + id)
		if bk:
			_cache[k] = bk
			var b0 := _baked("w0_" + id)
			_cache["w0:" + id] = b0 if b0 else bk
			return bk
		var base: ArrayMesh
		if OWN_GUNS.has(id):
			# modelo próprio: mantém as texturas e as miras de ferro que já vêm nele
			var n0 := _scene("res://assets/weapons/%s.glb" % OWN_GUNS[id])
			base = merge(n0, func(m): return _own_mat(m))
			n0.free()
			_cache[k] = base
			_cache["w0:" + id] = _cut(base, OWN_CUT.get(id, []))
			return base
		else:
			var n := _scene("res://assets/weapons/%s.glb" % id)
			base = merge(n, func(m): return _gun_mat(m))
			n.free()
		var L := sight_line(id)
		_cache["w0:" + id] = base
		if L.is_empty():
			_cache[k] = base
		else:
			var kit := Kit.new()
			kit.mesh_from(base, Transform3D.IDENTITY, Callable())
			_iron(kit, L, float(L.base) - 0.01, float(L.base) - 0.008)
			_cache[k] = kit.done()
	return _cache[k]

## miras de ferro exatas: a abertura da alça (anel; na pistola, entalhe) e a ponta da massa na mesma altura,
## numa linha reta paralela ao cano. b_r/b_f: de onde sobem (trilho ou topo da mira original)
static func _iron(kit: Kit, L: Dictionary, b_r: float, b_f: float) -> void:
	var mat := _mat(Color("16181a"), 0.5, 0.55)
	var sy: float = (L.rear as Vector3).y
	var rz: float = (L.rear as Vector3).z
	var fz: float = (L.front as Vector3).z
	if bool(L.notch):
		# pistola: bloco da alça com entalhe no meio (dois dentes) e lâmina fina na frente
		kit.box(mat, Vector3(0.016, sy - b_r - 0.003, 0.007), Vector3(0, (b_r + sy - 0.003) * 0.5, rz))
		for sx in [-1.0, 1.0]:
			kit.box(mat, Vector3(0.0045, 0.0045, 0.007), Vector3(sx * 0.0058, sy - 0.00025, rz))
		kit.box(mat, Vector3(0.0028, sy - b_f, 0.006), Vector3(0, (b_f + sy) * 0.5, fz))
		return
	# alça: base, haste, orelhas e o anel com o furo
	kit.box(mat, Vector3(0.020, 0.008, 0.030), Vector3(0, b_r + 0.004, rz))
	kit.box(mat, Vector3(0.012, maxf(0.002, sy - b_r - 0.006), 0.006), Vector3(0, (b_r + sy - 0.006) * 0.5 + 0.002, rz))
	for sx in [-1.0, 1.0]:
		kit.box(mat, Vector3(0.003, sy - b_r + 0.008, 0.012), Vector3(sx * 0.0095, (b_r + sy + 0.008) * 0.5, rz))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.0024
	ring.outer_radius = 0.0068
	ring.rings = 16
	ring.ring_segments = 8
	kit._add(mat, ring, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, sy, rz)))
	# massa: base, orelhas de proteção e o poste com a ponta na linha de mira
	kit.box(mat, Vector3(0.020, 0.008, 0.026), Vector3(0, b_f + 0.004, fz))
	for sx in [-1.0, 1.0]:
		kit.box(mat, Vector3(0.0032, sy - b_f + 0.004, 0.010), Vector3(sx * 0.0085, (b_f + sy + 0.004) * 0.5, fz), Vector3(0, 0, sx * -0.12))
	kit.box(mat, Vector3(0.0026, sy - b_f - 0.006, 0.0032), Vector3(0, (b_f + 0.008 + sy) * 0.5, fz))

## peças simples (caixa, cilindro, esfera) juntas numa malha
class Kit:
	var st := {}
	var order := []
	func _add(mat: Material, mesh: Mesh, tr: Transform3D) -> void:
		if not st.has(mat):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			st[mat] = s
			order.append(mat)
		(st[mat] as SurfaceTool).append_from(mesh, 0, tr)
	func box(mat: Material, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
		var b := BoxMesh.new()
		b.size = size
		_add(mat, b, Transform3D(Basis.from_euler(rot), pos))
	func cyl(mat: Material, r: float, h: float, pos: Vector3, rot := Vector3.ZERO, seg := 16, r2 := -1.0) -> void:
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r if r2 < 0.0 else r2
		c.height = h
		c.radial_segments = seg
		c.rings = 1
		_add(mat, c, Transform3D(Basis.from_euler(rot), pos))
	func sphere(mat: Material, r: float, pos: Vector3, scl := Vector3.ONE, half := false) -> void:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 18
		s.rings = 9
		s.is_hemisphere = half
		_add(mat, s, Transform3D(Basis.from_scale(scl), pos))
	func mesh_from(mesh: Mesh, tr: Transform3D, fix: Callable) -> void:
		for i in mesh.get_surface_count():
			var mat: Material = mesh.surface_get_material(i)
			if fix.is_valid():
				mat = fix.call(mat)
			if not st.has(mat):
				var s := SurfaceTool.new()
				s.begin(Mesh.PRIMITIVE_TRIANGLES)
				st[mat] = s
				order.append(mat)
			(st[mat] as SurfaceTool).append_from(mesh, i, tr)
	func done() -> ArrayMesh:
		var out := ArrayMesh.new()
		for mat in order:
			(st[mat] as SurfaceTool).commit(out)
			out.surface_set_material(out.get_surface_count() - 1, mat)
		return out

## modelo de um item do chão / da mochila (chave do catálogo ou "ammo:calibre")
static func item(key: String) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	var out: ArrayMesh
	if DZItems.WEAPONS.has(key):
		out = weapon(key)
	else:
		out = _baked("i_" + key.replace(":", "_"))
		if out == null:
			out = _ammo(key.substr(5)) if key.begins_with("ammo:") else _thing(key)
	_cache[key] = out
	return out

static func _ammo(cal: String) -> ArrayMesh:
	var K := Kit.new()
	var card := _mat(Color("8a6a3c"), 0.0, 0.85)
	var card2 := _mat(Color("6e5230"), 0.0, 0.9)
	var label := _mat({"a556": Color("3b5f2a"), "a545": Color("2f4f6b"), "a762": Color("7a2a20"), "a9": Color("c8a238"), "a45": Color("5a3f7a"), "a12": Color("b33024"), "a50": Color("1f1f22")}.get(cal, Color("3b5f2a")), 0.0, 0.7)
	var w := 0.16
	var d := 0.11
	var h := 0.05
	K.box(card, Vector3(w, 0.006, d), Vector3(0, 0.003, 0))
	K.box(card2, Vector3(w, h, 0.006), Vector3(0, h * 0.5, d * 0.5))
	K.box(card2, Vector3(w, h, 0.006), Vector3(0, h * 0.5, -d * 0.5))
	K.box(card2, Vector3(0.006, h, d), Vector3(w * 0.5, h * 0.5, 0))
	K.box(card2, Vector3(0.006, h, d), Vector3(-w * 0.5, h * 0.5, 0))
	K.box(label, Vector3(w * 0.7, h * 0.55, 0.002), Vector3(0, h * 0.5, d * 0.5 + 0.004))
	# tampa aberta caída para trás
	K.box(card, Vector3(w, 0.005, d * 0.9), Vector3(0, h + 0.02, -d * 0.5 - 0.035), Vector3(-1.1, 0, 0))
	var model: String = DZItems.CAL[cal].model
	var n := _scene("res://assets/items/%s.glb" % model)
	var src := merge(n)
	n.free()
	var aabb := src.get_aabb()
	var big := cal in ["a762", "a50"]
	var hgt := 0.075 if big else (0.045 if cal == "a12" else 0.05)
	var s := hgt / maxf(aabb.size.y, 0.001)
	var brass := _mat(Color("c49a45"), 0.85, 0.28)
	var cu := _mat(Color("b8653a"), 0.8, 0.32)
	var shell := _mat(Color("b42820"), 0.05, 0.55)
	var fix := func(m: Material) -> Material:
		var c: Color = (m as BaseMaterial3D).albedo_color if m is BaseMaterial3D else Color.WHITE
		var yellow := c.h > 0.08 and c.h < 0.2 and c.s > 0.2
		if cal == "a12":
			return brass if yellow else shell
		return brass if yellow else cu
	var nx := 5 if not big else 4
	var nz := 3 if not big else 3
	for ix in nx:
		for iz in nz:
			var p := Vector3((ix - (nx - 1) * 0.5) * (w - 0.02) / nx, 0.006, (iz - (nz - 1) * 0.5) * (d - 0.02) / nz)
			K.mesh_from(src, Transform3D(Basis.from_scale(Vector3.ONE * s), p), fix)
	return K.done()

const KIT_GLB := "res://assets/items/primeiro_socorros.glb"   # Primeiro Socorros (modelo do dono do jogo)
const KIT_W := 0.27                                               # largura real (m)

const NADE_GLB := "res://assets/items/granada_explosiva.glb"   # granada explosiva (modelo do dono do jogo)
const NADE_H := 0.16                                              # altura real (m)
const STUN_GLB := "res://assets/items/granada_atordoante.glb"   # granada atordoante (modelo do dono do jogo)

const MOLO_RES := "res://assets/items/molotov.res"   # coquetel molotov (pano do modelo do dono do jogo, vidro refeito)
const MOLO_H := 0.26                                    # altura real (m)

static func _thing(key: String) -> ArrayMesh:
	if key == "escudo":
		return load("res://scripts/shield.gd").folded_mesh()
	if key == "molotov" and ResourceLoader.exists(MOLO_RES):
		var holder := Node3D.new()
		var mm := MeshInstance3D.new()
		mm.mesh = load(MOLO_RES)
		holder.add_child(mm)
		var ms := MOLO_H / 1.9
		var mres := merge(holder, Callable(), Transform3D(Basis.from_scale(Vector3.ONE * ms), Vector3(0, 0.95 * ms, 0)))
		holder.free()
		return mres
	var nade_glb := NADE_GLB if key == "granada" else (STUN_GLB if key == "atordoante" else "")
	if nade_glb != "" and ResourceLoader.exists(nade_glb):
		var gn := _scene(nade_glb)
		var gs := NADE_H / 1.9                                    # o modelo tem 1,9 de altura, centrado na origem
		var gm := merge(gn, Callable(), Transform3D(Basis.from_scale(Vector3.ONE * gs), Vector3(0, 0.95 * gs, 0)))
		gn.free()
		return gm
	if key == "socorros" and ResourceLoader.exists(KIT_GLB):
		var kn := _scene(KIT_GLB)
		var ks := KIT_W / 1.9                                     # o modelo tem 1,9 de largura, centrado na origem
		var km := merge(kn, Callable(), Transform3D(Basis.from_scale(Vector3.ONE * ks), Vector3(0, 0.56 * ks, 0)))
		kn.free()
		return km
	var K := Kit.new()
	var it: Dictionary = DZItems.ITEMS.get(key, {})
	var t: String = it.get("type", "")
	match key:
		"bandagem":
			var gauze := _mat(Color("f1efe8"), 0.0, 0.95)
			K.cyl(gauze, 0.035, 0.07, Vector3(0, 0.035, 0), Vector3(0, 0, PI * 0.5), 18)
			K.cyl(_mat(Color("d8d4c8"), 0.0, 0.95), 0.012, 0.072, Vector3(0, 0.035, 0), Vector3(0, 0, PI * 0.5), 10)
			K.box(gauze, Vector3(0.068, 0.003, 0.09), Vector3(0, 0.002, 0.06))
		"socorros":
			var white := _mat(Color("eeeeea"), 0.05, 0.6)
			var red := _mat(Color("c62828"), 0.05, 0.55)
			K.box(white, Vector3(0.24, 0.07, 0.16), Vector3(0, 0.035, 0))
			K.box(red, Vector3(0.12, 0.004, 0.035), Vector3(0, 0.072, 0))
			K.box(red, Vector3(0.035, 0.004, 0.11), Vector3(0, 0.072, 0))
			K.box(_mat(Color("9a9a96"), 0.6, 0.4), Vector3(0.06, 0.012, 0.012), Vector3(0, 0.05, 0.085))
		"kit_medico":
			var bag := _mat(Color("b71c1c"), 0.0, 0.75)
			var white := _mat(Color("f2f2f2"), 0.0, 0.6)
			K.box(bag, Vector3(0.34, 0.16, 0.2), Vector3(0, 0.08, 0))
			K.box(white, Vector3(0.11, 0.004, 0.032), Vector3(0, 0.162, 0))
			K.box(white, Vector3(0.032, 0.004, 0.11), Vector3(0, 0.162, 0))
			K.box(_mat(Color("1d1d1f"), 0.3, 0.5), Vector3(0.3, 0.008, 0.008), Vector3(0, 0.16, 0.06))
			K.box(_mat(Color("222222"), 0.0, 0.8), Vector3(0.16, 0.02, 0.025), Vector3(0, 0.19, 0), Vector3(0, 0, 0))
		"energetico":
			var can := _mat(Color("1b5e20"), 0.75, 0.3)
			K.cyl(can, 0.033, 0.12, Vector3(0, 0.06, 0), Vector3.ZERO, 18)
			K.cyl(_mat(Color("c0c4c8"), 0.9, 0.25), 0.028, 0.01, Vector3(0, 0.125, 0), Vector3.ZERO, 18)
			K.cyl(_mat(Color("f9c80e"), 0.4, 0.4), 0.0335, 0.035, Vector3(0, 0.06, 0), Vector3.ZERO, 18)
		"analgesico":
			var bottle := _mat(Color("e07b1f"), 0.0, 0.25)
			K.cyl(bottle, 0.028, 0.08, Vector3(0, 0.04, 0), Vector3.ZERO, 16)
			K.cyl(_mat(Color("f4f4f0"), 0.0, 0.6), 0.03, 0.022, Vector3(0, 0.09, 0), Vector3.ZERO, 16)
			K.cyl(_mat(Color("fafafa"), 0.0, 0.8), 0.0285, 0.035, Vector3(0, 0.04, 0), Vector3.ZERO, 16)
		"granada", "fumaca", "atordoante":
			var n := _scene("res://assets/items/%s.glb" % it.model)
			var olive := _mat(Color("4d5a36"), 0.15, 0.6)
			var grey := _mat(Color("9aa0a6"), 0.4, 0.45)
			var steel := _mat(Color("5a5f66"), 0.7, 0.35)
			var blk := _mat(Color("1d1f22"), 0.45, 0.45)
			var fix := func(m: Material) -> Material:
				var c: Color = (m as BaseMaterial3D).albedo_color if m is BaseMaterial3D else Color.WHITE
				if key == "granada":
					return olive if (c.s > 0.15 and c.h > 0.2) else (grey if c.v > 0.7 else steel)
				if key == "fumaca":
					return _mat(Color("8f969c"), 0.3, 0.5) if (c.s > 0.15 and c.h > 0.2) else (_mat(Color("d8dcdf"), 0.2, 0.5) if c.v > 0.7 else blk)
				return _mat(Color("c8ccd0"), 0.5, 0.4) if c.v > 0.5 else blk
			var src := merge(n, fix)
			n.free()
			K.mesh_from(src, Transform3D.IDENTITY, Callable())
		_:
			if t == "helmet":
				var lv: int = it.lv
				var col: Color = [Color("55603f"), Color("3d4a33"), Color("1e2124")][lv - 1]
				var shell := _mat(col, 0.1 + 0.15 * lv, 0.6 - 0.1 * lv)
				K.sphere(shell, 0.13, Vector3(0, 0.0, 0), Vector3(1.0, 0.95, 1.12), true)
				K.cyl(_mat(Color("1a1c1e"), 0.2, 0.7), 0.135, 0.018, Vector3(0, 0.006, 0), Vector3.ZERO, 22, 0.14)
				if lv == 3:
					K.box(_mat(Color("2b2f33"), 0.5, 0.4), Vector3(0.05, 0.03, 0.03), Vector3(0, 0.1, 0.13))
				K.box(_mat(Color("222222"), 0.0, 0.8), Vector3(0.02, 0.005, 0.12), Vector3(0.12, 0.0, 0.0))
			elif t == "vest":
				var lv: int = it.lv
				var col: Color = [Color("6b6a52"), Color("3f4a3a"), Color("1f2326")][lv - 1]
				var fab := _mat(col, 0.0, 0.85)
				var dark := _mat(col.darkened(0.35), 0.0, 0.9)
				K.box(fab, Vector3(0.42, 0.05, 0.5), Vector3(0, 0.025, 0))
				for i in 3:
					K.box(dark, Vector3(0.1, 0.04, 0.12), Vector3((i - 1) * 0.12, 0.065, 0.13))
				K.box(dark, Vector3(0.36, 0.02, 0.06), Vector3(0, 0.06, -0.12))
				K.box(dark, Vector3(0.07, 0.02, 0.16), Vector3(0.15, 0.055, -0.27))
				K.box(dark, Vector3(0.07, 0.02, 0.16), Vector3(-0.15, 0.055, -0.27))
			elif t == "bag":
				var lv: int = it.lv
				var n := _scene("res://assets/items/backpack1.glb")
				var tint: Color = [Color(1, 1, 1), Color(0.75, 0.82, 0.7), Color(0.45, 0.45, 0.45)][lv - 1]
				var fix := func(m: Material) -> Material:
					if m is BaseMaterial3D and lv > 1:
						var c := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
						c.albedo_color = c.albedo_color * tint
						return c
					return m
				var s: float = [0.42, 0.48, 0.54][lv - 1]
				var src := merge(n, fix, Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(0, 0.035, 0)))
				n.free()
				K.mesh_from(src, Transform3D.IDENTITY, Callable())
			elif key == "silenciador":
				var n := _scene("res://assets/items/att_silencer_1.glb")
				var src := merge(n, func(m): return _mat(Color("202326"), 0.55, 0.42))
				n.free()
				var a := src.get_aabb()
				var s := 0.19 / maxf(a.size.x, 0.001)
				K.mesh_from(src, Transform3D(Basis.from_scale(Vector3.ONE * s), -a.get_center() * s + Vector3(0, 0.025, 0)), Callable())
			elif key == "holo":
				var blk := _mat(Color("1d1f22"), 0.5, 0.42)
				K.box(blk, Vector3(0.044, 0.01, 0.06), Vector3(0, 0.005, 0))
				K.box(blk, Vector3(0.005, 0.05, 0.03), Vector3(0.024, 0.035, 0.012))
				K.box(blk, Vector3(0.005, 0.05, 0.03), Vector3(-0.024, 0.035, 0.012))
				K.box(blk, Vector3(0.053, 0.005, 0.03), Vector3(0, 0.061, 0.012))
				# vidro: dá para ver através (o ponto vermelho aparece no meio quando se mira)
				var gl := StandardMaterial3D.new()
				gl.albedo_color = Color(0.55, 0.8, 1.0, 0.16)
				gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				gl.metallic_specular = 0.9
				gl.roughness = 0.05
				gl.cull_mode = BaseMaterial3D.CULL_DISABLED
				K.box(gl, Vector3(0.043, 0.05, 0.002), Vector3(0, 0.035, 0.012))
			elif key.begins_with("luneta"):
				var f := "att_scope_3" if key == "luneta2" else "att_scope_2"
				var n := _scene("res://assets/items/%s.glb" % f)
				var src := merge(n, func(m): return _mat(Color("202326"), 0.55, 0.42))
				n.free()
				var a := src.get_aabb()
				var L: float = {"luneta2": 0.2, "luneta4": 0.28, "luneta8": 0.36}[key]
				var s := L / maxf(a.size.x, 0.001)
				K.mesh_from(src, Transform3D(Basis.from_scale(Vector3.ONE * s), -a.get_center() * s + Vector3(0, a.size.y * s * 0.5, 0)), Callable())
			else:
				K.box(_mat(Color("6b7a3a"), 0.0, 0.8), Vector3(0.2, 0.12, 0.15), Vector3(0, 0.06, 0))
	return K.done()
