## Ferramenta (roda no computador, não vai no jogo): monta as malhas prontas das roupas do personagem masculino a partir
## do caimento calculado por tools/make_roupas.py (posição e normal do pano em cima de cada vértice da pele) e grava em
## res://assets/outfit/malhas/<peça>.res com a lista da pele que fica escondida dentro dela (meta "pele_dentro").
## O jogo só carrega essas malhas: nada de recortar a pele na hora de vestir.
##   godot --headless --path . -s res://tools/build_roupas.gd -- --in=/tmp/caimento.json
extends SceneTree

const DIR := "res://assets/outfit/malhas"

func _init() -> void:
	var inp := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--in="):
			inp = a.substr(5)
	var f := FileAccess.open(inp, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var ch: Node3D = load("res://scripts/char.gd").make("m")
	get_root().add_child(ch)
	var OF = load("res://scripts/outfit.gd")
	var body: MeshInstance3D = null
	for n in ch.find_children("*", "MeshInstance3D", true, false):
		if n.name == "RB_Body":
			body = n
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var torso := {}
	for nm in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "LeftShoulder", "RightShoulder", "LeftArm", "RightArm", "LeftUpLeg", "RightUpLeg"]:
		torso[nm] = true
	var legs := {}
	for nm in ["Hips", "Spine", "Spine1", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg"]:
		legs[nm] = true
	for key in data:
		var parts: PackedStringArray = String(key).split("_")
		var fn: Callable
		if parts[0] == "camiseta":
			fn = OF._shirt_fn.bind(torso, float(parts[1]))
		else:
			fn = OF._pants_fn.bind(legs, float(parts[1]), float(parts[2]), parts[3] == "1")
		var pano := []
		var masks := []
		for s in data[key]:
			var d: Array = s["disp"]
			var nr: Array = s["nrm"]
			var pd := PackedVector3Array()
			var pn := PackedVector3Array()
			pd.resize(d.size() / 3)
			pn.resize(d.size() / 3)
			for i in pd.size():
				pd[i] = Vector3(d[i * 3], d[i * 3 + 1], d[i * 3 + 2])
				pn[i] = Vector3(nr[i * 3], nr[i * 3 + 1], nr[i * 3 + 2])
			pano.append([pd, pn])
			masks.append(PackedInt32Array(s["hide"]))
		var m: ArrayMesh = OF._cut_mesh(body, fn, pano)
		m.set_meta("pele_dentro", masks)
		var path := "%s/%s.res" % [DIR, key]
		var err := ResourceSaver.save(m, path, ResourceSaver.FLAG_COMPRESS)
		print(path, ": ", m.surface_get_array_len(0), " vértices, ", m.surface_get_array_index_len(0) / 3, " triângulos, erro ", err)
	quit()
