## Ferramenta dos PACOTES DE CONTEÚDO (roda no computador / no GitHub, não vai no jogo). O mapa da ilha e as skins com
## arquivo próprio saem do APK e viram pacotes baixados dentro do jogo (scripts/baixar.gd, scripts/conteudo.gd):
##   godot --headless -s res://tools/conteudo_tool.gd -- plano   [saida.json]
##   godot --headless -s res://tools/conteudo_tool.gd -- pacotes <tudo.pck> <pasta> <build> [manifesto_antigo.json]
##   godot --headless -s res://tools/conteudo_tool.gd -- excluir <pasta>
## "plano": o que vai em cada pacote e o que fica no APK (e por quê).
## "pacotes": tira de tudo.pck (o jogo exportado inteiro, com o conteúdo) um pacote por recurso, com os arquivos
##   exportados de cada um (.import + texturas do celular, .remap + recurso convertido...), e escreve o manifesto
##   (<pasta>/conteudo.json e res://conteudo.json, que vai no APK), a lista do que sai do APK (<pasta>/excluir.txt) e
##   em <pasta>/enviar os pacotes novos (os iguais aos do manifesto antigo continuam os mesmos no servidor).
## "excluir": põe a lista no exclude_filter do preset Android (export_presets.cfg): o APK e a atualização saem sem o
##   conteúdo. Só no CI (o arquivo não volta para o git).
## Fica no APK (vai para a base) o arquivo que:
##  - mais de um recurso usa, ou o jogo abre direto (preload, ou o caminho escrito em outro script / cena);
##  - algum arquivo da base usa (dependência de recurso ou #include de shader), ou usa arquivo de outro pacote.
## Ícones e imagens das telas nunca saem (a skin aparece escurecida debaixo da nuvem antes de baixar).
extends SceneTree

const Conteudo = preload("res://scripts/conteudo.gd")
## scripts dos sistemas de skin: o caminho escrito neles é o catálogo (eles perguntam a baixar.gd antes de abrir)
const CATALOGOS := ["res://scripts/gun_skin.gd", "res://scripts/outfit.gd", "res://scripts/veh_skin.gd", "res://scripts/mochila.gd"]
## não contam: catálogo de downloads, o pré-carregamento (só carrega o que existe) e as ferramentas
const IGNORA := ["res://scripts/conteudo.gd", "res://scripts/baixar.gd", "res://scripts/keep.gd"]
const PULA_PASTAS := ["res://.godot", "res://android", "res://tools", "res://build", "res://addons", "res://android_plugin"]
const TEXTO := ["gd", "tscn", "tres", "gdshader", "gdshaderinc", "cfg", "godot"]
const RECURSO := ["tscn", "tres", "res", "scn", "material", "glb", "gltf", "obj", "gdshader", "gdshaderinc"]
## muda quando o jeito de montar os pacotes muda (todos saem de novo)
const FORMATO := 1

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var code := 1
	if a.size() >= 1:
		match a[0]:
			"plano":
				var p := _plano()
				_mostra(p)
				if a.size() >= 2:
					var f := FileAccess.open(a[1], FileAccess.WRITE)
					f.store_string(JSON.stringify(p, " "))
				code = 0
			"pacotes":
				if a.size() >= 4:
					code = _pacotes(a[1], a[2], int(a[3]), a[4] if a.size() >= 5 else "")
			"excluir":
				if a.size() >= 2:
					code = _excluir(a[1])
	if code == 1 and (a.is_empty() or not a[0] in ["plano", "pacotes", "excluir"]):
		print("uso: plano [saida.json] | pacotes <tudo.pck> <pasta> <build> [manifesto_antigo.json] | excluir <pasta>")
	quit(code)

# ---------------- plano ----------------

## {"itens": {id: [arquivos]}, "base": {arquivo: motivo}}
func _plano() -> Dictionary:
	var itens := {}
	var dono := {}                 # arquivo -> [ids]
	for id in Conteudo.itens():
		var fs := Conteudo.arquivos(id)
		if fs.is_empty():
			continue
		itens[id] = Array(fs)
		for f in fs:
			if not dono.has(f):
				dono[f] = []
			dono[f].append(id)
	var base := {}
	var mapa := {}                 # arquivo do mapa: o código do mapa abre direto (só roda com o mapa baixado)
	for f in dono:
		if String(dono[f][0]).begins_with("mapa:"):
			mapa[f] = true
		if (dono[f] as Array).size() > 1:
			base[f] = "usado por " + ", ".join(dono[f])
		if String(f).get_extension() in ["gd", "gdc", "cs", "gdextension"]:
			base[f] = "código fica no APK (pacote de conteúdo com código = trapaça: scripts/baixar.gd)"
	# o código: preload fica; caminho escrito fora do catálogo fica (o mapa pode: o código dele só roda com ele baixado)
	var textos := []
	_lista(["res://"], TEXTO, textos)
	var cont := {}                 # arquivo -> vezes escrito
	var onde := {}                 # arquivo -> scripts/cenas onde aparece
	var re_pre := RegEx.create_from_string("preload\\(\\s*\"(res://[^\"]+)\"")
	var re_inc := RegEx.create_from_string("#include\\s+\"(res://[^\"]+)\"")
	var re_str := RegEx.create_from_string("res://[^\"'\\s)]+")
	var incluidos := {}            # shader -> [includes]
	for t in textos:
		if t in IGNORA:
			continue
		var s := FileAccess.get_file_as_string(t)
		for m in re_pre.search_all(s):
			var p := m.get_string(1)
			if dono.has(p) and not base.has(p):
				base[p] = "preload em " + t
		for m in re_inc.search_all(s):
			if not incluidos.has(t):
				incluidos[t] = []
			incluidos[t].append(m.get_string(1))
		for m in re_str.search_all(s):
			var p := m.get_string()
			if not dono.has(p):
				continue
			cont[p] = int(cont.get(p, 0)) + 1
			if not onde.has(p):
				onde[p] = []
			if not (onde[p] as Array).has(t):
				onde[p].append(t)
	for p in cont:
		if base.has(p) or mapa.has(p):
			continue
		for t in onde[p]:
			if not t in CATALOGOS:
				base[p] = "escrito em " + t
		if not base.has(p) and int(cont[p]) > 1:
			base[p] = "escrito %d vezes em %s" % [cont[p], ", ".join(onde[p])]
	# dependências: arquivo da base não pode usar arquivo de pacote; pacote só usa a base ou ele mesmo
	var todos := []
	_lista(["res://"], RECURSO, todos)
	var deps := {}
	for r in todos:
		var d := _deps(r)
		for inc in incluidos.get(r, []):
			if not d.has(inc):
				d.append(inc)
		if not d.is_empty():
			deps[r] = d
	var mudou := true
	while mudou:
		mudou = false
		for r in deps:
			var pac := _pacote_de(r, dono, base)
			for d in deps[r]:
				var dp := _pacote_de(d, dono, base)
				if dp == "" or dp == pac:
					continue
				base[d] = ("usado por " + r) if pac == "" else ("usado por %s (pacote %s)" % [r, pac])
				mudou = true
	var out := {}
	for id in itens:
		var fs := []
		for f in itens[id]:
			if not base.has(f):
				fs.append(f)
		if not fs.is_empty():
			fs.sort()
			out[id] = fs
	var bs := {}
	for f in base:
		if dono.has(f):
			bs[f] = base[f]
	return {"itens": out, "base": bs}

func _pacote_de(f: String, dono: Dictionary, base: Dictionary) -> String:
	if base.has(f) or not dono.has(f):
		return ""
	return String(dono[f][0])

func _deps(r: String) -> Array:
	var out := []
	for d in ResourceLoader.get_dependencies(r):
		var s := String(d)
		var p := s.get_slice("::", s.get_slice_count("::") - 1)
		if not p.begins_with("res://"):
			var u := s.get_slice("::", 0)
			if u.begins_with("uid://"):
				var id := ResourceUID.text_to_id(u)
				p = ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
		if p.begins_with("res://") and not out.has(p):
			out.append(p)
	return out

func _lista(dirs: Array, exts: Array, out: Array) -> void:
	for d in dirs:
		var dd := String(d)
		if dd.trim_suffix("/") in PULA_PASTAS:
			continue
		for f in DirAccess.get_files_at(dd):
			if f.get_extension().to_lower() in exts:
				out.append(dd.path_join(f))
		var subs := []
		for s in DirAccess.get_directories_at(dd):
			if not s.begins_with("."):
				subs.append(dd.path_join(s))
		_lista(subs, exts, out)

func _mostra(p: Dictionary) -> void:
	var total := 0
	var grupos := {}
	for id in p.itens:
		var b := 0
		for f in p.itens[id]:
			b += _tam(f)
		total += b
		var g := Conteudo.grupo(id)
		grupos[g] = int(grupos.get(g, 0)) + b
		print("%-44s %4d arquivos %8.2f MB" % [id, (p.itens[id] as Array).size(), b / 1048576.0])
	print("--- fica no APK:")
	for f in p.base:
		print("  %s  <- %s" % [f, p.base[f]])
	for g in grupos:
		print("grupo %-10s %8.1f MB" % [g, grupos[g] / 1048576.0])
	print("TOTAL: %d recursos, %.1f MB (arquivos do projeto)" % [p.itens.size(), total / 1048576.0])

func _tam(f: String) -> int:
	var fa := FileAccess.open(f, FileAccess.READ)
	return fa.get_length() if fa else 0

# ---------------- pacotes ----------------

func _pacotes(tudo: String, pasta: String, build: int, antigo: String) -> int:
	var p := _plano()
	_mostra(p)
	var idx := {}                  # caminho (com res://) -> entrada do pacote exportado
	for e in _read(tudo):
		var k := String(e.path)
		if not k.begins_with("res://"):
			k = "res://" + k
		idx[k] = e
	if idx.is_empty():
		push_error("pacote do jogo vazio: " + tudo)
		return 1
	var velho := {}
	if antigo != "" and FileAccess.file_exists(antigo):
		var d = JSON.parse_string(FileAccess.get_file_as_string(antigo))
		if d is Dictionary and d.get("itens") is Dictionary:
			velho = d.itens
	DirAccess.make_dir_recursive_absolute(pasta.path_join("enviar"))
	var src := FileAccess.open(tudo, FileAccess.READ)
	var tmp := pasta.path_join("tmp")
	DirAccess.make_dir_recursive_absolute(tmp)
	var man := {}
	var excl := []
	var novos := 0
	var faltou := 0
	for id in p.itens:
		var ents := {}             # caminho no pacote -> entrada
		var ok_fs := []
		for f in p.itens[id]:
			var es := _exportados(f, idx, src)
			if es.is_empty():
				print("  ! %s: %s não está no jogo exportado (fica de fora)" % [id, f])
				faltou += 1
				continue
			ok_fs.append(f)
			for e in es:
				ents[e] = idx[e]
		if ok_fs.is_empty():
			continue
		var ks := ents.keys()
		ks.sort()
		# a assinatura vem dos arquivos do projeto (o arquivo + o .import) e dos caminhos exportados, não dos bytes
		# exportados: o GitHub importa tudo de novo a cada versão e as malhas saem com bytes diferentes. Assim o
		# pacote só muda (e o jogador só baixa de novo) quando a skin ou o mapa mudam de verdade.
		var fs_ord: Array = ok_fs.duplicate()
		fs_ord.sort()
		var assinatura := "%s|%d\n" % [Engine.get_version_info().string, FORMATO]
		for f in fs_ord:
			var imp: String = f + ".import"
			assinatura += "%s:%s:%s\n" % [f, FileAccess.get_md5(f), FileAccess.get_md5(imp) if FileAccess.file_exists(imp) else ""]
		for k in ks:
			assinatura += k + "\n"
		var m := assinatura.md5_text()
		var seg := String(id).replace(":", "_").replace("/", "_")
		var item := {"m": m, "c": String(ok_fs[0])}
		var v: Dictionary = velho.get(id, {})
		if String(v.get("m", "")) == m and String(v.get("f", "")) != "":
			item.f = v.f
			item.s = int(v.s)
			item.h = String(v.h)
		else:
			var nome := "%s_%s.pck" % [seg, m.substr(0, 8)]
			var out := pasta.path_join("enviar").path_join(nome)
			var pk := PCKPacker.new()
			if pk.pck_start(out) != OK:
				push_error("não criou " + out)
				return 1
			var n := 0
			for k in ks:
				var e: Dictionary = ents[k]
				src.seek(e.ofs)
				var tf := tmp.path_join("f%d" % n)
				var w := FileAccess.open(tf, FileAccess.WRITE)
				w.store_buffer(src.get_buffer(e.size))
				w.close()
				pk.add_file(k, tf)
				n += 1
			pk.flush()
			item.f = nome
			item.s = FileAccess.open(out, FileAccess.READ).get_length()
			item.h = FileAccess.get_sha256(out)
			novos += 1
		man[id] = item
		excl.append_array(ok_fs)
	# limpa os temporários
	for f in DirAccess.get_files_at(tmp):
		DirAccess.remove_absolute(tmp.path_join(f))
	DirAccess.remove_absolute(tmp)
	var mj := JSON.stringify({"v": build, "itens": man})
	for dest in [pasta.path_join("conteudo.json"), "res://conteudo.json"]:
		var f := FileAccess.open(dest, FileAccess.WRITE)
		f.store_string(mj)
		f.close()
	excl.sort()
	var fe := FileAccess.open(pasta.path_join("excluir.txt"), FileAccess.WRITE)
	fe.store_string(",".join(excl))
	fe.close()
	var bytes := 0
	for id in man:
		bytes += int(man[id].s)
	print("pacotes: %d recursos (%d novos para enviar), %.1f MB; %d arquivos saem do APK; %d faltando" % [man.size(), novos,
		bytes / 1048576.0, excl.size(), faltou])
	return 0

## os arquivos do jogo exportado que vêm de um arquivo do projeto: ele mesmo, o .import e o que foi importado
## (texturas do celular), o .remap e o recurso convertido
func _exportados(f: String, idx: Dictionary, src: FileAccess) -> Array:
	var out := []
	if idx.has(f):
		out.append(f)
	for suf in [".import", ".remap"]:
		var k: String = f + suf
		if not idx.has(k):
			continue
		out.append(k)
		var e: Dictionary = idx[k]
		src.seek(e.ofs)
		var txt := src.get_buffer(e.size).get_string_from_utf8()
		for m in RegEx.create_from_string("res://\\.godot/[^\"]+").search_all(txt):
			var g := m.get_string()
			if idx.has(g) and not out.has(g):
				out.append(g)
	return out

## lê o índice do pacote do Godot (o mesmo de tools/pack_tool.gd)
func _read(path: String) -> Array:
	var out := []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("não abriu " + path)
		return out
	if f.get_32() != 0x43504447:
		push_error("não é um pacote do Godot")
		return out
	var fmt := f.get_32()
	f.get_32()
	f.get_32()
	f.get_32()
	var base := 0
	var dir := 0
	if fmt >= 2:
		f.get_32()
		base = f.get_64()
	if fmt >= 3:
		dir = f.get_64()
	for i in 16:
		f.get_32()
	if fmt >= 3:
		f.seek(dir)
	var n := f.get_32()
	for i in n:
		var sl := f.get_32()
		var pb := f.get_buffer(sl)
		var z := pb.find(0)
		if z >= 0:
			pb = pb.slice(0, z)
		var p := pb.get_string_from_utf8()
		var ofs := f.get_64()
		var size := f.get_64()
		var md5 := f.get_buffer(16).hex_encode()
		if fmt >= 2:
			f.get_32()
		out.append({"path": p, "ofs": base + ofs, "size": size, "md5": md5})
	return out

# ---------------- excluir ----------------

func _excluir(pasta: String) -> int:
	var lista := FileAccess.get_file_as_string(pasta.path_join("excluir.txt")).strip_edges()
	var cfg := "res://export_presets.cfg"
	var linhas := FileAccess.get_file_as_string(cfg).split("\n")
	var sec := ""
	var feito := false
	for i in linhas.size():
		var l := linhas[i]
		if l.begins_with("["):
			sec = l.strip_edges()
		elif sec == "[preset.0]" and l.begins_with("exclude_filter="):
			linhas[i] = "exclude_filter=\"%s\"" % lista
			feito = true
	if not feito:
		push_error("exclude_filter do preset Android não achado")
		return 1
	var f := FileAccess.open(cfg, FileAccess.WRITE)
	f.store_string("\n".join(linhas))
	f.close()
	print("exclude_filter: ", lista.count(",") + (1 if lista != "" else 0), " arquivos fora do APK")
	return 0
