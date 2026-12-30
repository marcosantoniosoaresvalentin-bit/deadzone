## Monta uma vez no computador os modelos das armas e dos itens do chão e salva prontos em assets/baked.
## No celular, montar esses modelos (juntar as peças dos .glb) levava até ~1 s cada e travava o jogo.
##   godot --headless --path . -s res://tools/bake_models.gd
## Rode de novo sempre que mudar uma arma ou item (o jogo usa o modelo pronto se ele existir).
extends SceneTree

const M = preload("res://scripts/models.gd")
const DZItems = preload("res://scripts/items.gd")
## holo e lunetas: já vêm prontas de tools/build_holo.gd e tools/build_lunetas.gd
const SKIP := ["escudo", "moedas", "adrenalina", "holo", "luneta2", "luneta3", "luneta4", "luneta6", "luneta8", "luneta_tat",
	"capacete1", "capacete2", "capacete3", "colete1", "colete2", "colete3"]

func _init() -> void:
	var dir := "res://assets/baked"
	DirAccess.make_dir_recursive_absolute(dir)
	M.no_baked = true
	var n := 0
	for id in DZItems.WEAPONS:
		if M.OWN_GUNS.has(id):
			continue
		M.weapon(String(id))
		n += _save(M._cache["w:" + id], "w_" + id)
		n += _save(M._cache["w0:" + id], "w0_" + id)
	for key in DZItems.ITEMS:
		if String(key) in SKIP or DZItems.WEAPONS.has(key):
			continue
		n += _save(M.item(String(key)), "i_" + key)
	for cal in DZItems.CAL:
		n += _save(M.item("ammo:" + cal), "i_ammo_" + cal)
	print("modelos prontos: ", n)
	quit()

func _save(m: ArrayMesh, nm: String) -> int:
	if m == null:
		return 0
	var e := ResourceSaver.save(m, "res://assets/baked/%s.res" % nm, ResourceSaver.FLAG_COMPRESS)
	if e != OK:
		push_error("não salvou " + nm)
		return 0
	return 1
