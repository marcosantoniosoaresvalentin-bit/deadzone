## Ferramenta (roda no computador, não vai no jogo): confere se as malhas prontas das roupas da personagem feminina
## (assets/outfit/malhas_f/, feitas por tools/build_roupas.gd --ch=f) estão todas lá e são do corpo que está no projeto
## agora (assets/female.glb): uma para cada peça dela do catálogo (tools/export_corpo.gd chaves(): o "corte" de cada
## camiseta/calça "g":"f", as variantes por dentro do cano e as de iniciante), mesmo número de vértices em cada superfície
## ("corpo_nv"), lista da pele escondida dentro da roupa ("pele_dentro") com índices que existem no corpo e todos bem
## dentro do corte da peça (OF.corte_fn: a pele escondida fora do pano seria um buraco no corpo), ossos do pano ("pano")
## e ossos da pele do corpo. Malha que sobra na pasta (peça que não existe mais) só aparece como aviso.
## Sai com código 1 se alguma não servir (aí é rodar de novo o refazer: export_corpo -> make_roupas -> build_roupas).
##   godot --headless --path . -s res://tools/confere_roupas_f.gd [-- --chaves=lista.json]
##     --chaves: confere também as peças desta lista (JSON: lista de chaves ou objeto com listas)
extends SceneTree

const EXP := preload("res://tools/export_corpo.gd")
## a pele escondida tem de ficar pelo menos isto (cm) para dentro do corte (tools/make_roupas.py deixa 3 ou mais)
const MARGEM := 1.0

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
	var chaves: PackedStringArray = EXP.chaves(OF, "f")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--chaves="):
			var d = JSON.parse_string(FileAccess.get_file_as_string(a.substr(9)))
			var l: Array = d.values() if d is Dictionary else (d if d is Array else [])
			for v in l:
				for k in (v if v is Array else [v]):
					if not chaves.has(String(k)):
						chaves.append(String(k))
	var arqs: Array[String] = []
	for k in chaves:
		arqs.append("%s/%s.res" % [OF.MALHAS_F, k])
	var nvs := []
	for si in src.get_surface_count():
		nvs.append(src.surface_get_array_len(si))
	print("corpo feminino: vértices por superfície ", nvs, ", ", nbind, " ossos na pele, ", arqs.size(), " peças")
	var ref := _ref_pele(OF, body, src)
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
			var pior := 1e9
			if not (pd is Array) or (pd as Array).size() != src.get_surface_count():
				erros.append("sem a pele escondida (pele_dentro)")
			else:
				var fn: Callable = OF.corte_fn(arq.get_file().get_basename(), "f")
				var fora := 0
				for si in (pd as Array).size():
					var L := PackedInt32Array(pd[si])
					esc += L.size()
					for v in L:
						if v < 0 or v >= int(nvs[si]):
							erros.append("pele_dentro com vértice %d fora da superfície %d" % [v, si])
							break
						var r: PackedFloat32Array = fn.call(ref[si][0][v], ref[si][1][v])
						var fv: float = r[0] if not r.is_empty() else -4.0
						if fv < MARGEM:
							fora += 1
						pior = minf(pior, fv)
				if fora > 0:
					erros.append("%d vértices da pele escondida fora do corte ou na borda (pior %.2f cm)" % [fora, pior])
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
			print(arq, ": ", m.surface_get_array_len(0), " vértices, pele escondida ", esc, " (%.1f cm ou mais para dentro do corte)" % pior, ", ossos de pano ",
				(m.get_meta("pano", {}) as Dictionary).get("ossos", []).size() if m.has_meta("pano") else 0)
		if erros.is_empty():
			print("OK ", arq)
		else:
			print("RUIM ", arq, ": ", "; ".join(erros))
			ruins += 1
	# malha de peça que não existe mais no catálogo (o refazer apaga)
	for fl in DirAccess.get_files_at(OF.MALHAS_F):
		if fl.ends_with(".res") and not chaves.has(fl.get_basename()):
			print("SOBRA ", OF.MALHAS_F, "/", fl, " (nenhuma peça usa)")
	print("CONFERE_ROUPAS_F ", "OK" if ruins == 0 else "FALHOU (%d)" % ruins)
	quit(1 if ruins > 0 else 0)

## por superfície do corpo: [posição nas medidas de referência, osso principal] de cada vértice (a mesma conta do
## outfit.gd _part: mistura dos ossos com os pesos da pele)
func _ref_pele(OF, body: MeshInstance3D, src: Mesh) -> Array:
	var xf: Array = OF._ref_xf(body)
	var sk: Skin = body.skin
	var sk3: Skeleton3D = OF.skel(body)
	var out := []
	for si in src.get_surface_count():
		var a: Array = src.surface_get_arrays(si)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var B = a[Mesh.ARRAY_BONES]
		var W = a[Mesh.ARRAY_WEIGHTS]
		var nb: int = B.size() / V.size()
		var Q := PackedVector3Array()
		Q.resize(V.size())
		var bn := PackedStringArray()
		bn.resize(V.size())
		for i in V.size():
			var pr := Vector3.ZERO
			var ws := 0.0
			var bi := 0
			var bw := -1.0
			for k in nb:
				var w := float(W[i * nb + k])
				if w > bw:
					bw = w
					bi = int(B[i * nb + k])
				if w <= 0.0:
					continue
				var x: Array = xf[int(B[i * nb + k])]
				pr += w * ((x[0] as Basis) * (V[i] - (x[1] as Vector3)) + (x[2] as Vector3))
				ws += w
			Q[i] = pr / ws if ws > 0.0 else V[i]
			var nm := String(sk.get_bind_name(bi))
			bn[i] = nm if nm != "" else sk3.get_bone_name(sk.get_bind_bone(bi))
		out.append([Q, bn])
	return out
