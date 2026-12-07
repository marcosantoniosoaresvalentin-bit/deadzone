## Monta no computador as animações dos personagens (masculino e feminino) e salva prontas em
## assets/anim_lib_m.res e anim_lib_f.res. Montar no celular levava ~10 s cada no começo da partida.
##   godot --headless --path . -s res://tools/bake_anims.gd
## Rode de novo sempre que mudar animations.glb ou o retarget em scripts/anim.gd.
extends SceneTree

func _init() -> void:
	var A = load("res://scripts/anim.gd")
	var C = load("res://scripts/char.gd")
	A.no_baked = true
	for k in ["m", "f"]:
		var n: Node = C.make(k)
		var lib: AnimationLibrary = A._libs.get(k)
		if lib == null:
			push_error("sem animações para " + k)
			continue
		var e := ResourceSaver.save(lib, "res://assets/anim_lib_%s.res" % k)
		print(k, ": ", lib.get_animation_list().size(), " animações, ", "ok" if e == OK else "ERRO")
		n.free()
	quit()
