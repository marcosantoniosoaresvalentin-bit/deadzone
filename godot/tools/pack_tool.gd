## Ferramenta das atualizações (roda no computador / no GitHub, não vai no jogo):
##   godot --headless -s res://tools/pack_tool.gd -- list     <pacote.pck>
##   godot --headless -s res://tools/pack_tool.gd -- manifest <pacote.pck> <saida.json>
##   godot --headless -s res://tools/pack_tool.gd -- delta    <pacote.pck> <base.json> <saida.pck>
## "manifest" guarda a impressão digital (md5) de cada arquivo do jogo da versão base (a que está no APK).
## "delta" monta um pacote só com os arquivos novos ou diferentes da base: é isso que o celular baixa.
extends SceneTree

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var code := 1
	if a.size() >= 2:
		match a[0]:
			"list":
				for e in _read(a[1]):
					print("%10d  %s  %s" % [e.size, e.md5, e.path])
				code = 0
			"manifest":
				var m := {}
				for e in _read(a[1]):
					m[e.path] = e.md5
				var f := FileAccess.open(a[2], FileAccess.WRITE)
				f.store_string(JSON.stringify(m))
				print("manifesto: ", m.size(), " arquivos")
				code = 0
			"delta":
				code = _delta(a[1], a[2], a[3])
	else:
		print("uso: list|manifest|delta ...")
	quit(code)

## lê o índice do pacote do Godot (formato 2 até o 4.4, formato 3 depois): caminho, posição, tamanho e md5 de cada arquivo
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
	var flags := 0
	var base := 0
	var dir := 0
	if fmt >= 2:
		flags = f.get_32()
		base = f.get_64()
	if fmt >= 3:
		dir = f.get_64()      # formato 3 (Godot 4.5+): o índice fica no fim do pacote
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

func _delta(full: String, base_json: String, out_path: String) -> int:
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base_json))
	if base == null:
		push_error("manifesto da base inválido")
		return 1
	var list := _read(full)
	var tmp := OS.get_cache_dir().path_join("dz_delta")
	DirAccess.make_dir_recursive_absolute(tmp)
	var src := FileAccess.open(full, FileAccess.READ)
	var pk := PCKPacker.new()
	if pk.pck_start(out_path) != OK:
		push_error("não criou " + out_path)
		return 1
	var n := 0
	var bytes := 0
	for e in list:
		if base.get(e.path, "") == e.md5:
			continue
		src.seek(e.ofs)
		var data := src.get_buffer(e.size)
		var tf := tmp.path_join("f%d" % n)
		var w := FileAccess.open(tf, FileAccess.WRITE)
		w.store_buffer(data)
		w.close()
		pk.add_file(e.path, tf)
		n += 1
		bytes += e.size
		print("  + ", e.path, "  (", e.size, ")")
	pk.flush()
	print("atualização: ", n, " arquivos, ", bytes, " bytes")
	return 0
