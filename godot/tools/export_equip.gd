## Ferramenta (roda no computador, não vai no jogo): grava o corpo dos dois personagens em arquivos binários para o
## cálculo do colete e dos capacetes (tools/make_equip.py). Por personagem, na pose de descanso, em cm, no espaço da
## malha do corpo: posição, normal e UV de cada vértice, os 4 ossos mais fortes com os pesos, a superfície e os
## triângulos; as juntas (origem de cada osso) e o pai de cada osso. Vão junto as malhas prontas das camisetas e das
## calças de cada um (assets/outfit/malhas/ no masculino, assets/outfit/malhas_f/ na feminina, se existir): o colete
## tem que passar por cima de todas.
##   godot --headless --path . -s res://tools/export_equip.gd -- --out=/tmp/equip [--ch=f]
## Saída: <out>/<m|f>_meta.json, <out>/<m|f>_v.f32 (n x 8: posição, normal, uv), _b.i32 (n x 4), _w.f32 (n x 4),
## _s.i32 (n), _t.i32 (m x 3) e <out>/<m|f>_roupa_<k>_v.f32 e _t.i32 de cada roupa pronta. --ch: só esse personagem.
extends SceneTree

func _grava(path: String, data) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if data is PackedFloat32Array:
		f.store_buffer((data as PackedFloat32Array).to_byte_array())
	else:
		f.store_buffer((data as PackedInt32Array).to_byte_array())
	f.close()

func _init() -> void:
	var out := ""
	var kinds := ["m", "f"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--ch="):
			kinds = [a.substr(5)]
	DirAccess.make_dir_recursive_absolute(out)
	for kind in kinds:
		var ch: Node3D = load("res://scripts/char.gd").make(kind)
		get_root().add_child(ch)
		var body: MeshInstance3D = null
		for n in ch.find_children("*", "MeshInstance3D", true, false):
			if n.name == "RB_Body":
				body = n
		var sk: Skin = body.skin
		var s3: Skeleton3D = DZAnim.find_skeleton(ch)
		var names := []
		var joints := {}
		for i in sk.get_bind_count():
			var nm := String(sk.get_bind_name(i))
			if nm == "":
				nm = s3.get_bone_name(sk.get_bind_bone(i))
			names.append(nm)
			var o: Vector3 = sk.get_bind_pose(i).affine_inverse().origin
			joints[nm] = [o.x, o.y, o.z]
		var parent := {}
		for b in s3.get_bone_count():
			var p := s3.get_bone_parent(b)
			parent[s3.get_bone_name(b)] = s3.get_bone_name(p) if p >= 0 else ""
		var VV := PackedFloat32Array(); var BB := PackedInt32Array(); var WW := PackedFloat32Array()
		var SS := PackedInt32Array(); var TT := PackedInt32Array()
		var base := 0
		var src: Mesh = body.get_meta("malha_orig", body.mesh)
		var tex := ""
		for s in src.get_surface_count():
			var a: Array = src.surface_get_arrays(s)
			var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var B = a[Mesh.ARRAY_BONES]
			var W = a[Mesh.ARRAY_WEIGHTS]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var nb: int = B.size() / pv.size()
			for i in pv.size():
				VV.append_array([pv[i].x, pv[i].y, pv[i].z, pn[i].x, pn[i].y, pn[i].z,
					uv[i].x if uv.size() > 0 else 0.0, uv[i].y if uv.size() > 0 else 0.0])
				# os 4 ossos mais fortes (a feminina tem até 8)
				var par := []
				for j in nb:
					var w: float = W[i * nb + j]
					if w > 0.0:
						par.append([w, int(B[i * nb + j])])
				par.sort_custom(func(x, y): return x[0] > y[0])
				var soma := 0.0
				for j in mini(4, par.size()):
					soma += par[j][0]
				for j in 4:
					if j < par.size():
						BB.append(par[j][1])
						WW.append(par[j][0] / maxf(soma, 1e-6))
					else:
						BB.append(0)
						WW.append(0.0)
				SS.append(s)
			for t in idx.size():
				TT.append(idx[t] + base)
			base += pv.size()
			var mat = src.surface_get_material(s)
			if mat is ShaderMaterial and mat.get_shader_parameter("tex_cor"):
				tex = (mat.get_shader_parameter("tex_cor") as Texture2D).resource_path
			elif mat is StandardMaterial3D and mat.albedo_texture:
				tex = mat.albedo_texture.resource_path
		_grava(out + "/%s_v.f32" % kind, VV)
		_grava(out + "/%s_b.i32" % kind, BB)
		_grava(out + "/%s_w.f32" % kind, WW)
		_grava(out + "/%s_s.i32" % kind, SS)
		_grava(out + "/%s_t.i32" % kind, TT)
		var roupas := []
		var dir := "res://assets/outfit/malhas/" if kind == "m" else "res://assets/outfit/malhas_f/"
		if DirAccess.dir_exists_absolute(dir):
			for fn in DirAccess.get_files_at(dir):
				if not fn.ends_with(".res") or fn.contains("recorte"):
					continue
				var m: Mesh = load(dir + fn)
				if m == null:
					continue
				var rv := PackedFloat32Array(); var rt := PackedInt32Array()
				var rb := 0
				for s in m.get_surface_count():
					var a: Array = m.get_surface_arrays(s) if m.has_method("get_surface_arrays") else m.surface_get_arrays(s)
					var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
					for p in pv:
						rv.append_array([p.x, p.y, p.z])
					for t in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
						rt.append(t + rb)
					rb += pv.size()
				var k := fn.get_basename()
				_grava(out + "/%s_roupa_%s_v.f32" % [kind, k], rv)
				_grava(out + "/%s_roupa_%s_t.i32" % [kind, k], rt)
				roupas.append(k)
		var meta := {"names": names, "joints": joints, "parent": parent, "tex": tex, "n": base, "roupas": roupas}
		var f := FileAccess.open(out + "/%s_meta.json" % kind, FileAccess.WRITE)
		f.store_string(JSON.stringify(meta))
		f.close()
		print(kind, ": vértices ", base, ", triângulos ", TT.size() / 3, ", ossos ", names.size(), ", roupas ", roupas, ", textura ", tex)
		ch.queue_free()
	quit()
