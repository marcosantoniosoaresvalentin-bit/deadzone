## Ferramenta (roda no computador, não vai no jogo): grava a cabeça dos dois personagens em JSON para o cálculo dos
## acessórios do rosto (tools/make_acessorios.py). Por personagem: vértices da pele acima do peito (posição, normal e UV de
## descanso, cm, no espaço da malha do corpo), superfície, triângulos, peso dos ossos da cabeça (a cabeça e os ossos do rosto) e do
## cabelo com física (DZH*), as juntas do esqueleto (origem de cada osso na pose de descanso) e a textura da pele.
##   godot --headless --path . -s res://tools/export_cabeca.gd -- --out=/tmp/cabeca.json --noanim
extends SceneTree

const Z0 := 128.0          # só o que fica acima disto (cm): cabeça, pescoço e ombros

func _init() -> void:
	var out_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
	var out := {}
	for kind in ["m", "f"]:
		var ch: Node3D = load("res://scripts/char.gd").make(kind)
		get_root().add_child(ch)
		var body: MeshInstance3D = null
		for n in ch.find_children("*", "MeshInstance3D", true, false):
			if n.name == "RB_Body":
				body = n
		var sk: Skin = body.skin
		var s3: Skeleton3D = DZAnim.find_skeleton(ch)
		var head := s3.find_bone("Head")
		var bind_name := []
		var joints := {}
		for i in sk.get_bind_count():
			var nm := String(sk.get_bind_name(i))
			if nm == "":
				nm = s3.get_bone_name(sk.get_bind_bone(i))
			bind_name.append(nm)
			var o: Vector3 = sk.get_bind_pose(i).affine_inverse().origin
			joints[nm] = [o.x, o.y, o.z]
		# osso da família da cabeça (a própria cabeça e os do rosto, filhos dela)
		var da_cabeca := {}
		for b in s3.get_bone_count():
			var p := b
			while p >= 0:
				if p == head:
					da_cabeca[s3.get_bone_name(b)] = true
					break
				p = s3.get_bone_parent(p)
		var V := []; var N := []; var UV := []; var I := []; var WH := []; var WC := []; var S := []
		var base := 0
		var src: Mesh = body.get_meta("malha_orig", body.mesh)
		var tex := ""
		for s in src.get_surface_count():
			var a: Array = src.surface_get_arrays(s)
			var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var B = a[Mesh.ARRAY_BONES]
			var W = a[Mesh.ARRAY_WEIGHTS]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var nb: int = B.size() / pv.size()
			var remap := PackedInt32Array()
			remap.resize(pv.size())
			remap.fill(-1)
			for i in pv.size():
				if pv[i].z < Z0:
					continue
				remap[i] = base
				base += 1
				V.append_array([snappedf(pv[i].x, 0.0001), snappedf(pv[i].y, 0.0001), snappedf(pv[i].z, 0.0001)])
				N.append_array([snappedf(pn[i].x, 0.0001), snappedf(pn[i].y, 0.0001), snappedf(pn[i].z, 0.0001)])
				UV.append_array([snappedf(uv[i].x, 0.00001), snappedf(uv[i].y, 0.00001)] if uv.size() > 0 else [0.0, 0.0])
				var wh := 0.0
				var wc := 0.0
				for j in nb:
					var w: float = W[i * nb + j]
					if w <= 0.0:
						continue
					var nm: String = bind_name[B[i * nb + j]]
					if da_cabeca.has(nm):
						wh += w
					if nm.begins_with("DZH"):
						wc += w
				WH.append(snappedf(wh, 0.001))
				S.append(s)
				WC.append(snappedf(wc, 0.001))
			for t in range(0, idx.size(), 3):
				var a0 := remap[idx[t]]
				var a1 := remap[idx[t + 1]]
				var a2 := remap[idx[t + 2]]
				if a0 >= 0 and a1 >= 0 and a2 >= 0:
					I.append_array([a0, a1, a2])
			# a textura da pele (masculino: o material do shader da pele; feminina: o material do modelo)
			var mat = src.surface_get_material(s)
			if mat is ShaderMaterial and mat.get_shader_parameter("tex_cor"):
				tex = (mat.get_shader_parameter("tex_cor") as Texture2D).resource_path
			elif mat is StandardMaterial3D and mat.albedo_texture:
				tex = mat.albedo_texture.resource_path
		out[kind] = {"V": V, "N": N, "UV": UV, "I": I, "wh": WH, "wc": WC, "S": S, "joints": joints, "tex": tex}
		print(kind, ": vértices ", V.size() / 3, ", triângulos ", I.size() / 3, ", textura ", tex)
		ch.queue_free()
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	quit()
