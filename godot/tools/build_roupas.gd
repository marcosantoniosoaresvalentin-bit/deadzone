## Ferramenta (roda no computador, não vai no jogo): monta as malhas prontas das roupas do personagem masculino (ou, com
## --ch=f, da personagem feminina) a partir do caimento calculado por tools/make_roupas.py (posição e normal do pano em
## cima de cada vértice da pele) e grava em res://assets/outfit/malhas/<peça>.res (a feminina em malhas_f/) com a lista
## da pele que fica escondida dentro dela (meta "pele_dentro", índices dos vértices do corpo; "corpo_nv" = quantos
## vértices cada superfície do corpo tinha). O jogo só carrega essas malhas: nada de recortar a pele na hora de vestir.
## Cada malha leva também a física do pano (tools/pano_rig.gd: ossos, correntes e colisores que scripts/pano.gd monta no
## personagem).
##   godot --headless --path . -s res://tools/build_roupas.gd -- --in=/tmp/caimento.json [--ch=f]
extends SceneTree

const RIG := preload("res://tools/pano_rig.gd")

func _init() -> void:
	var inp := ""
	var kind := "m"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--in="):
			inp = a.substr(5)
		elif a.begins_with("--ch="):
			kind = a.substr(5)
	var f := FileAccess.open(inp, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var ch: Node3D = load("res://scripts/char.gd").make(kind)
	get_root().add_child(ch)
	if String(ch.get_meta("ch", "m")) != kind:
		push_error("personagem %s não existe (DZChar.KINDS)" % kind)
		quit(1)
		return
	var OF = load("res://scripts/outfit.gd")
	var DIR: String = OF.malhas(kind)
	RIG.CH = kind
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
	# calças primeiro: a camiseta mede nelas o raio das coxas que a empurram (tools/pano_rig.gd)
	var keys := data.keys()
	keys.sort_custom(func(x, y): return String(x).begins_with("calca") and not String(y).begins_with("calca"))
	RIG.CALCA_V = PackedVector3Array()
	for key in keys:
		var parts: PackedStringArray = String(key).split("_")
		var fn: Callable
		if parts[0] == "camiseta":
			fn = OF._shirt_fn.bind(torso, float(parts[1]), parts.size() > 2 and parts[2] == "recorte", kind)
		else:
			fn = OF._pants_fn.bind(legs, float(parts[1]), float(parts[2]), parts[3] == "1", kind)
		var pano := []
		var masks := []
		var src: Mesh = body.get_meta("malha_orig", body.mesh)
		var sl: Array = data[key]
		for si in sl.size():
			var s: Dictionary = sl[si]
			var d: Array = s["disp"]
			var nr: Array = s["nrm"]
			# o caimento guarda um valor por vértice do corpo: feito em outro corpo (modelo trocado depois do
			# export_corpo.gd) não serve — para aqui em vez de gravar peça torta
			if sl.size() != src.get_surface_count() or d.size() / 3 != src.surface_get_array_len(si):
				push_error("%s: caimento feito para outro corpo (superfície %d: %d vértices no caimento, %d no corpo): rode de novo tools/export_corpo.gd e tools/make_roupas.py" % [key, si, d.size() / 3, src.surface_get_array_len(si) if si < src.get_surface_count() else -1])
				quit(1)
				return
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
		if parts[0] == "calca":
			RIG.CALCA_V.append_array(m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		m.set_meta("pele_dentro", masks)
		var nvs := []
		for si in src.get_surface_count():
			nvs.append(src.surface_get_array_len(si))
		m.set_meta("corpo_nv", nvs)
		m = RIG.rig(m, String(key), body)          # ossos de pano onde o tecido fica solto (scripts/pano.gd)
		var path := "%s/%s.res" % [DIR, key]
		var err := ResourceSaver.save(m, path, ResourceSaver.FLAG_COMPRESS)
		print(path, ": ", m.surface_get_array_len(0), " vértices, ", m.surface_get_array_index_len(0) / 3, " triângulos, erro ", err)
	quit()
