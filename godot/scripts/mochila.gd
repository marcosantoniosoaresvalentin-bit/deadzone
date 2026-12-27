## Mochilas (níveis 1, 2 e 3): modelo do chão e a mochila nas costas do personagem.
## Modelos feitos por tools/build_mochila.gd; a física nas costas fica em mochila_fis.gd.
extends RefCounted

## encaixe por personagem: quanto sobe/desce em relação ao masculino, onde fica o encosto (z) e a escala. As alças da
## personagem (tools/build_mochila.gd, HARN_F) são medidas no corpo dela e convertidas com este encaixe: mudou aqui,
## refazer as alças (godot --headless --path . -s res://tools/build_mochila.gd -- --ch=f)
const FIT := {"m": [0.025, -0.145, 1.0], "f": [0.0, -0.12, 0.94]}
## de colete (equip.gd): a mochila vai por cima dele, mais para trás (a placa das costas do colete), sem as alças
## próprias (presa no colete; as alças passariam por dentro das do colete)
const COLETE_Z := {"m": -0.066, "f": -0.065}

static var _cache := {}
## skin com arquivo próprio que o jogador ainda não baixou (scripts/baixar.gd): a mochila fica com a pintura original
const Baixar = preload("res://scripts/baixar.gd")
static var _bag_de := {}          # skin -> id da roupa (outfit.gd BAGS: a skin de mochila é vendida como roupa)

## skins de mochila: só mudam a cor/estampa de cada parte (nome da superfície da malha). Ficam na loja como roupa
## (outfit.gd, BAGS) e vestidas em Game.profile.outfit["bag"]. Servem em qualquer nível: "ref" = nível em que a estampa
## foi desenhada; nos outros ela é redimensionada pela largura da mochila, então encaixa do mesmo jeito.
const SKINS := {
	"pixel_rubro": {"ref": 1, "lona": "shader:res://assets/items/mochila_pixel.gdshader", "fundo": Color(0.04, 0.04, 0.045),
		"fita": Color(0.6, 0.06, 0.07), "etiq": Color(0.9, 0.66, 0.2), "metal": Color(0.95, 0.72, 0.25), "tela": Color(0.08, 0.08, 0.09)},
	"magma": {"ref": 2, "lona": "shader:res://assets/items/mochila_magma.gdshader", "fundo": Color(0.03, 0.028, 0.028),
		"fita": Color(0.07, 0.06, 0.06), "etiq": Color(1.0, 0.45, 0.08), "metal": Color(0.35, 0.33, 0.32), "tela": Color(0.06, 0.05, 0.05)},
	# lendária: espaço em movimento, ferragens douradas e estrelas soltando da mochila ("fx")
	"nebulosa": {"ref": 2, "fx": "estrelas", "lona": "shader:res://assets/items/mochila_nebulosa.gdshader", "fundo": Color(0.05, 0.02, 0.09),
		"acolch": Color(0.04, 0.03, 0.08), "fita": Color(0.85, 0.62, 0.2), "etiq": Color(1.0, 0.78, 0.3), "metal": Color(1.0, 0.8, 0.35),
		"plast": Color(0.12, 0.05, 0.2), "tela": Color(0.1, 0.04, 0.16), "cordao": Color(0.9, 0.7, 0.25)},
	# lote 3 (comum = cores, rara = desenho, lendária = efeito)
	"trilha": {"ref": 3, "lona": Color(0.2, 0.36, 0.22), "fundo": Color(0.13, 0.15, 0.13), "acolch": Color(0.22, 0.22, 0.24),
		"fita": Color(0.95, 0.45, 0.08), "etiq": Color(0.95, 0.5, 0.1), "metal": Color(0.12, 0.12, 0.12), "plast": Color(0.05, 0.05, 0.05),
		"tela": Color(0.12, 0.2, 0.13), "cordao": Color(0.95, 0.45, 0.08)},
	"muro": {"ref": 2, "lona": "shader:res://assets/items/mochila_muro.gdshader", "params": {"grafite": "res://assets/items/mochila_muro_grafite.png"},
		"fundo": Color(0.3, 0.29, 0.28), "acolch": Color(0.12, 0.12, 0.13), "fita": Color(0.05, 0.05, 0.05), "etiq": Color(1.0, 0.2, 0.55),
		"metal": Color(0.8, 0.8, 0.82), "plast": Color(0.06, 0.06, 0.06), "tela": Color(0.1, 0.1, 0.11), "cordao": Color(1.0, 0.82, 0.1)},
	# lendária: núcleo de energia em volta da etiqueta (que acende), ondas pelas juntas e faíscas soltando ("fx")
	"reator": {"ref": 2, "fx": "faiscas", "lona": "shader:res://assets/items/mochila_reator.gdshader", "fundo": Color(0.05, 0.055, 0.065),
		"acolch": Color(0.06, 0.065, 0.075), "fita": Color(0.1, 0.11, 0.13), "etiq": Color(0.6, 0.95, 1.0), "etiq_luz": Color(0.15, 0.85, 1.0),
		"metal": Color(0.75, 0.8, 0.86), "plast": Color(0.05, 0.05, 0.06), "tela": Color(0.03, 0.06, 0.08), "cordao": Color(0.2, 0.85, 1.0),
		"cordao_luz": Color(0.1, 0.7, 1.0)},
}
## cores das faíscas de cada efeito ("fx"): começo e fim
const FX_CORES := {"estrelas": [Color(1.0, 0.85, 0.4), Color(0.4, 0.9, 1.0)], "faiscas": [Color(0.55, 1.0, 1.0), Color(0.1, 0.55, 1.0)]}

## aplica a skin nas superfícies de uma malha de mochila (mi); "" = original
static func paint(mi: MeshInstance3D, skin: String, lv := 0) -> void:
	var S: Dictionary = SKINS.get(skin, {}) if baixada(skin) else {}
	var esc := 1.0
	if lv > 0 and S.has("ref"):
		esc = _width(lv) / _width(int(S.ref))
	for i in mi.mesh.get_surface_count():
		mi.set_surface_override_material(i, null)
		var nm := String(mi.mesh.surface_get_name(i))
		if not S.has(nm):
			continue
		var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
		if S[nm] is String and String(S[nm]).begins_with("shader:"):
			var sm := ShaderMaterial.new()
			sm.shader = load(String(S[nm]).substr(7))
			if src and src.albedo_texture:
				sm.set_shader_parameter("tecido", src.albedo_texture)
			sm.set_shader_parameter("esc", esc)
			var P: Dictionary = S.get("params", {})
			for k in P:
				sm.set_shader_parameter(k, load(String(P[k])) if String(P[k]).begins_with("res://") else P[k])
			mi.set_surface_override_material(i, sm)
		elif src:
			var m := src.duplicate() as StandardMaterial3D
			m.albedo_color = S[nm]
			if nm == "metal" or nm == "etiq" or (nm == "fita" and S.has("fx")):
				m.metallic = 0.85
				m.roughness = 0.3
			if S.has(nm + "_luz"):                 # a peça acende (lendária)
				m.emission_enabled = true
				m.emission = S[nm + "_luz"]
				m.emission_energy_multiplier = 2.0
			mi.set_surface_override_material(i, m)

## largura + profundidade da mochila daquele nível (a estampa escala por ela)
static func _width(lv: int) -> float:
	var sz := mesh(lv).get_aabb().size
	return sz.x + sz.z

## cor da fita solta (pontas que balançam) com a skin
static func strap_color(skin: String, base: Color) -> Color:
	var S: Dictionary = SKINS.get(skin, {})
	return S.get("fita", base)

## part: "" = mochila do chão, "_corpo" = corpo que balança nas costas, "_alcas" = alças nos ombros (feminino),
## "_alcas_m" = alças nos ombros (masculino), "_baixo"/"_baixo_m" = regulagens de baixo das alças (paradas, de longe)
static func mesh(lv: int, part := "") -> ArrayMesh:
	var key := "%d%s" % [clampi(lv, 1, 3), part]
	if not _cache.has(key):
		_cache[key] = load("res://assets/items/mochila%s.res" % key)
	return _cache[key]

## põe (lv > 0) ou tira (lv = 0) a mochila das costas do personagem feito por DZChar.make; skin = skin daquele nível
static func wear(model: Node3D, lv: int, skin := "") -> void:
	if model == null:
		return
	var sk: Skeleton3D = DZAnim.find_skeleton(model)
	if sk == null:
		return
	var old := sk.get_node_or_null("Mochila")
	if old:
		sk.remove_child(old)
		old.queue_free()
	if lv <= 0:
		return
	var f = load("res://scripts/mochila_fis.gd").new()
	f.name = "Mochila"
	var ch := String(model.get_meta("ch", "m"))
	var fit: Array = (FIT.get(ch, FIT["m"]) as Array).duplicate()
	if int(model.get_meta("colete", 0)) > 0:
		fit[1] = float(fit[1]) + float(COLETE_Z.get(ch, COLETE_Z["m"]))
		fit.append(1)
	f.setup(model, sk, clampi(lv, 1, 3), fit)
	sk.add_child(f)
	var kc = model.get_meta("chav", [])
	if kc is Array and not (kc as Array).is_empty():
		f.set_chav(kc)
	if skin != "" and SKINS.has(skin) and f.corpo and baixada(skin):
		paint(f.corpo, skin, clampi(lv, 1, 3))
		paint(f.alcas, skin, clampi(lv, 1, 3))
		if f.baixo_mi:
			paint(f.baixo_mi, skin, clampi(lv, 1, 3))
		if f.mat:
			f.mat.albedo_color = strap_color(skin, f.mat.albedo_color)
		if SKINS[skin].has("fx"):
			_sparkles(f.corpo, String(SKINS[skin].fx))

## chaveiros pendurados na mochila do personagem (6 lugares, chaveiros.gd LUGARES; "" = vazio): guarda no personagem
## (a próxima mochila que ele vestir já vem com eles) e troca na mochila que ele está usando
static func chaveiros(model: Node3D, ids: Array) -> void:
	if model == null:
		return
	model.set_meta("chav", ids.duplicate())
	var sk: Skeleton3D = DZAnim.find_skeleton(model)
	var f = sk.get_node_or_null("Mochila") if sk else null
	if f and f.has_method("set_chav"):
		f.set_chav(ids)

## tela de carregamento (aquecer.gd): a física das costas dos 3 níveis montada uma vez, fora da cena, no personagem do
## jogador. A busca dos pontos da pele (mochila_fis.gd _pick) lê a malha do corpo da placa de vídeo e passa por todos os
## vértices: era na primeira mochila de cada nível, no meio da partida. O resultado fica guardado por nível.
static func preparar(model: Node3D) -> void:
	if model == null:
		return
	var sk: Skeleton3D = DZAnim.find_skeleton(model)
	if sk == null:
		return
	var fit: Array = (FIT.get(String(model.get_meta("ch", "m")), FIT["m"]) as Array).duplicate()
	for lv in [1, 2, 3]:
		var f = load("res://scripts/mochila_fis.gd").new()
		f.setup(model, sk, lv, fit)
		f.free()

## a skin pode aparecer? (o pacote dela já foi baixado, ou ela não tem arquivo próprio)
static func baixada(skin: String) -> bool:
	if skin == "":
		return true
	if _bag_de.is_empty():
		var B: Dictionary = load("res://scripts/outfit.gd").BAGS
		for id in B:
			_bag_de[String((B[id] as Dictionary).get("skin", ""))] = String(id)
	return Baixar.roupa(String(_bag_de.get(skin, "")))

## brilhos que saem da mochila lendária e ficam para trás quando o personagem anda (poucos: leve no celular)
static func _sparkles(mi: MeshInstance3D, fx := "estrelas") -> void:
	var bb := mi.mesh.get_aabb()
	var p := CPUParticles3D.new()
	p.name = "Brilho"
	p.amount = 16
	p.lifetime = 1.6
	p.local_coords = false
	p.position = bb.get_center()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = bb.size * 0.5
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0, 0.12, 0)
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.08
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0))
	sc.add_point(Vector2(0.2, 1))
	sc.add_point(Vector2(1, 0))
	p.scale_amount_curve = sc
	var cs: Array = FX_CORES.get(fx, FX_CORES["estrelas"])
	var g := Gradient.new()
	g.set_color(0, cs[0])
	g.set_color(1, cs[1])
	p.color_initial_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.018)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _star_tex()
	q.material = m
	p.mesh = q
	mi.add_child(p)

## estrelinha de 4 pontas (feita uma vez)
static func _star_tex() -> Texture2D:
	if _cache.has("star"):
		return _cache["star"]
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5) / (n * 0.5)
			var core := clampf(1.0 - d.length() * 2.2, 0.0, 1.0)
			var ray := clampf(1.0 - absf(d.x) * 9.0, 0.0, 1.0) * clampf(1.0 - absf(d.y), 0.0, 1.0) + clampf(1.0 - absf(d.y) * 9.0, 0.0, 1.0) * clampf(1.0 - absf(d.x), 0.0, 1.0)
			var a := clampf(core + ray * 0.8, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	_cache["star"] = t
	return t
