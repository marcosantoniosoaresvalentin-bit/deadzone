## Mochilas (níveis 1, 2 e 3): modelo do chão e a mochila nas costas do personagem.
## Modelos feitos por tools/build_mochila.gd; a física nas costas fica em mochila_fis.gd.
extends RefCounted

## encaixe por personagem: quanto sobe/desce em relação ao masculino, onde fica o encosto (z) e a escala
const FIT := {"m": [0.0, -0.112, 1.0], "f": [-0.055, -0.098, 0.94]}

static var _cache := {}

## part: "" = mochila do chão, "_corpo" = corpo que balança nas costas, "_alcas" = alças nos ombros
static func mesh(lv: int, part := "") -> ArrayMesh:
	var key := "%d%s" % [clampi(lv, 1, 3), part]
	if not _cache.has(key):
		_cache[key] = load("res://assets/items/mochila%s.res" % key)
	return _cache[key]

## põe (lv > 0) ou tira (lv = 0) a mochila das costas do personagem feito por DZChar.make
static func wear(model: Node3D, lv: int) -> void:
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
	f.setup(model, sk, clampi(lv, 1, 3), FIT.get(String(model.get_meta("ch", "m")), FIT["m"]))
	sk.add_child(f)
