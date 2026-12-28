## Ferramenta (roda no computador, não vai no jogo): monta as malhas prontas das roupas do personagem masculino (ou, com
## --ch=f, da personagem feminina) a partir do caimento calculado por tools/make_roupas.py (posição e normal do pano em
## cima de cada vértice da pele) e grava em res://assets/outfit/malhas/<peça>.res (a feminina em malhas_f/) com a lista
## da pele que fica escondida dentro dela (meta "pele_dentro", índices dos vértices do corpo; "corpo_nv" = quantos
## vértices cada superfície do corpo tinha). O jogo só carrega essas malhas: nada de recortar a pele na hora de vestir.
## Cada malha leva também a física do pano (tools/pano_rig.gd: ossos, correntes e colisores que scripts/pano.gd monta no
## personagem).
## O corte de cada peça sai do nome dela (OF.corte_fn: camiseta_<corte>, calca_<corte>; a mesma conta do jogo).
##   godot --headless --path . -s res://tools/build_roupas.gd -- --in=/tmp/caimento.json [--ch=f]
##     [--dir=<pasta>]    grava em outra pasta (conferência; padrão: a do personagem, OF.malhas)
##     [--so=k1,k2]       grava só estas peças (as calças das outras ainda entram na medida das coxas da camiseta)
extends SceneTree

const RIG := preload("res://tools/pano_rig.gd")

func _init() -> void:
	var inp := ""
	var kind := "m"
	var dir := ""
	var so := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--in="):
			inp = a.substr(5)
		elif a.begins_with("--ch="):
			kind = a.substr(5)
		elif a.begins_with("--dir="):
			dir = a.substr(6)
		elif a.begins_with("--so="):
			so = a.substr(5).split(",", false)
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
	var DIR: String = OF.malhas(kind) if dir == "" else dir
	RIG.CH = kind
	var body: MeshInstance3D = null
	for n in ch.find_children("*", "MeshInstance3D", true, false):
		if n.name == "RB_Body":
			body = n
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# calças primeiro: a camiseta mede nelas o raio das coxas que a empurram (tools/pano_rig.gd)
	var keys := data.keys()
	keys.sort_custom(func(x, y): return String(x).begins_with("calca") and not String(y).begins_with("calca"))
	RIG.CALCA_V = PackedVector3Array()
	# o cós mais alto das calças desta rodada: a barra da camiseta passa por cima da calça abaixo dele (tools/pano_rig.gd)
	RIG.COS = OF.waist(kind)
	for key in keys:
		if String(key).begins_with("calca_"):
			RIG.COS = maxf(RIG.COS, float(OF.corte_cal(String(key).substr(6)).cos))
	for key in keys:
		var parts: PackedStringArray = String(key).split("_")
		var grava := so.is_empty() or so.has(String(key))
		if not grava and parts[0] != "calca":
			continue
		# o corte pelo nome da peça (manga, barra, decote, cós...): o mesmo do jogo quando falta a malha pronta
		var fn: Callable = OF.corte_fn(String(key), kind)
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
		if not grava:
			continue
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
