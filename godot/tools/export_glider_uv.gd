## Malha do planador para a skin feita em código (tools/make_planador_rei_lobo.py): para o corpo e a hélice,
## grava posição, normal e uv de cada vértice (8 floats) e os índices dos triângulos.
## Uso: godot --headless --path . -s tools/export_glider_uv.gd -- <pasta de saída>
extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("falta a pasta de saída")
		quit(1)
		return
	var out := String(args[0]).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(out)
	for nm in ["glider_body", "glider_prop"]:
		var m: Mesh = load("res://assets/vehicles/%s.res" % nm)
		var a := m.surface_get_arrays(0)
		var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var f := PackedFloat32Array()
		f.resize(P.size() * 8)
		for i in P.size():
			var b := i * 8
			f[b] = P[i].x; f[b + 1] = P[i].y; f[b + 2] = P[i].z
			f[b + 3] = N[i].x; f[b + 4] = N[i].y; f[b + 5] = N[i].z
			f[b + 6] = U[i].x; f[b + 7] = U[i].y
		var fa := FileAccess.open(out + nm + "_v.bin", FileAccess.WRITE)
		fa.store_buffer(f.to_byte_array())
		fa.close()
		var fi := FileAccess.open(out + nm + "_i.bin", FileAccess.WRITE)
		fi.store_buffer(I.to_byte_array())
		fi.close()
		print(nm, ": ", P.size(), " vértices, ", I.size() / 3, " triângulos")
	quit()
