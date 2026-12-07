## Mochila nas costas do personagem (e o modelo do chão). Modelos feitos por tools/build_mochila.gd.
## Os níveis 2 e 3 ainda usam o modelo do nível 1 com outra cor, até ganharem o modelo deles.
extends RefCounted

const GROUND := "res://assets/items/mochila1.res"
const WORN := "res://assets/items/mochila1_costas.res"
## cor de cada nível (multiplica a lona)
const TINT := [Color(1, 1, 1), Color(0.72, 0.68, 0.55), Color(0.42, 0.42, 0.44)]
## encaixe nas costas por personagem: altura do fundo da mochila, distância do encosto até o centro e escala
const FIT := {"m": [1.02, -0.112, 1.0], "f": [0.965, -0.098, 0.94]}

static var _cache := {}

## malha da mochila do nível lv (worn = versão com as alças passando pelos ombros)
static func mesh(lv: int, worn := false) -> ArrayMesh:
	lv = clampi(lv, 1, 3)
	var key := "%d%s" % [lv, "w" if worn else ""]
	if _cache.has(key):
		return _cache[key]
	var src: ArrayMesh = load(WORN if worn else GROUND)
	var out := src
	if lv > 1:
		out = src.duplicate() as ArrayMesh
		for i in out.get_surface_count():
			var m := out.surface_get_material(i)
			if m is StandardMaterial3D and String(m.resource_name) in ["lona", "fundo", "etiq"]:
				var c := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				c.albedo_color = c.albedo_color * TINT[lv - 1]
				out.surface_set_material(i, c)
	_cache[key] = out
	return out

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
	var bi := sk.find_bone("Spine2")
	if bi < 0:
		return
	var fit: Array = FIT.get(String(model.get_meta("ch", "m")), FIT["m"])
	# onde a mochila fica no espaço do personagem (de frente para +z): virada para trás, encostada nas costas
	var want := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * float(fit[2])), Vector3(0, float(fit[0]), float(fit[1])))
	# o nó do personagem vem escalado (o modelo é em centímetros): passa de metros para a medida dele
	var k := 1.0 / maxf(model.transform.basis.get_scale().x, 1e-6)
	want = Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO) * want
	# do esqueleto até o personagem (os nós podem ainda não estar na árvore)
	var sx := Transform3D.IDENTITY
	var n: Node = sk
	while n != null and n != model:
		if n is Node3D:
			sx = (n as Node3D).transform * sx
		n = n.get_parent()
	var ba := BoneAttachment3D.new()
	ba.name = "Mochila"
	ba.bone_name = "Spine2"
	sk.add_child(ba)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(lv, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.transform = (sx * sk.get_bone_global_rest(bi)).affine_inverse() * want
	ba.add_child(mi)
