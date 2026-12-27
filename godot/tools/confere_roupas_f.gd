## Ferramenta (roda no computador, não vai no jogo): confere se as malhas prontas da roupa de iniciante da personagem
## feminina (assets/outfit/malhas_f/, feitas por tools/build_roupas.gd --ch=f) são do corpo que está no projeto agora
## (assets/female.glb): mesmo número de vértices em cada superfície ("corpo_nv"), lista da pele escondida dentro da
## roupa ("pele_dentro") com índices que existem no corpo, ossos do pano ("pano") e ossos da pele do corpo.
## Sai com código 1 se alguma não servir (aí é rodar de novo o refazer: export_corpo -> make_roupas -> build_roupas).
##   godot --headless --path . -s res://tools/confere_roupas_f.gd
extends SceneTree

func _init() -> void:
	var OF = load("res://scripts/outfit.gd")
	var ch: Node3D = load("res://scripts/char.gd").make("f")
	get_root().add_child(ch)
	if String(ch.get_meta("ch", "m")) != "f":
		push_error("personagem feminina não existe (DZChar.KINDS)")
		quit(1)
		return
	var body: MeshInstance3D = OF._body(ch)
	var src: Mesh = body.get_meta("malha_orig", body.mesh)
	var nbind: int = body.skin.get_bind_count()
	var it_s: Dictionary = OF.SHIRTS[OF.BASE_SHIRT_F]
	var it_p: Dictionary = OF.PANTS[OF.BASE_PANTS_F]
	var arqs: Array[String] = [
		"%s/camiseta_%d%s.res" % [OF.MALHAS_F, int(it_s.get("sleeve", OF.SLEEVE)), "_recorte" if bool(it_s.get("recorte", false)) else ""],
		"%s/calca_%.1f_%.2f_%d.res" % [OF.MALHAS_F, float(it_p.get("cuff", OF.CUFF)), float(it_p.get("solta", 1.0)), 0]]
	var nvs := []
	for si in src.get_surface_count():
		nvs.append(src.surface_get_array_len(si))
	print("corpo feminino: vértices por superfície ", nvs, ", ", nbind, " ossos na pele")
	var ruins := 0
	for arq in arqs:
		var erros: Array[String] = []
		if not ResourceLoader.exists(arq):
			print("FALTA ", arq)
			ruins += 1
			continue
		var m := load(arq) as ArrayMesh
		if m == null or m.get_surface_count() == 0 or m.surface_get_array_len(0) == 0:
			erros.append("malha vazia")
		else:
			var cn = m.get_meta("corpo_nv", [])
			if not (cn is Array) or str(cn) != str(nvs):
				erros.append("feita em outro corpo (corpo_nv %s)" % str(cn))
			var pd = m.get_meta("pele_dentro", [])
			var esc := 0
			if not (pd is Array) or (pd as Array).size() != src.get_surface_count():
				erros.append("sem a pele escondida (pele_dentro)")
			else:
				for si in (pd as Array).size():
					var L := PackedInt32Array(pd[si])
					esc += L.size()
					for v in L:
						if v < 0 or v >= int(nvs[si]):
							erros.append("pele_dentro com vértice %d fora da superfície %d" % [v, si])
							break
			if not m.has_meta("pano") or not m.has_meta("pano_skin"):
				erros.append("sem a física do pano (tools/pano_rig.gd)")
			var B: PackedInt32Array = m.surface_get_arrays(0)[Mesh.ARRAY_BONES]
			var nb := 0
			if m.has_meta("pano_skin"):
				nb = (m.get_meta("pano_skin") as Skin).get_bind_count()
			var mx := -1
			for b in B:
				mx = maxi(mx, b)
			if mx >= maxi(nb, nbind):
				erros.append("osso %d não existe na pele (%d)" % [mx, maxi(nb, nbind)])
			print(arq, ": ", m.surface_get_array_len(0), " vértices, pele escondida ", esc, ", ossos de pano ",
				(m.get_meta("pano", {}) as Dictionary).get("ossos", []).size() if m.has_meta("pano") else 0)
		if erros.is_empty():
			print("OK ", arq)
		else:
			print("RUIM ", arq, ": ", "; ".join(erros))
			ruins += 1
	print("CONFERE_ROUPAS_F ", "OK" if ruins == 0 else "FALHOU (%d)" % ruins)
	quit(1 if ruins > 0 else 0)
