## Ferramenta (roda no computador, não vai no jogo): mede a frente do tronco de cada personagem na pose de descanso e
## grava scripts/tronco_frente.gd. A frente fica numa tabela presa no osso Spine1: lado (x, para a direita do
## personagem), altura (y, ao longo da coluna) e quanto a pele vai para a frente (z), em cm. scripts/hold.gd usa a
## tabela para a arma baixa não entrar na barriga nem no peito.
##   godot --headless --path . -s res://tools/tronco_frente.gd
extends SceneTree

const X0 := -24.0
const DX := 3.0
const NX := 17
const Y0 := -40.0
const DY := 5.0
const NY := 15
const TRONCO := ["Hips", "Spine", "Spine1", "Spine2"]

func _initialize() -> void:
	Game.init()
	_run()

func _run() -> void:
	var out := "## Gerado por tools/tronco_frente.gd (não editar à mão): frente do tronco de cada personagem na pose de descanso,\n"
	out += "## presa no osso Spine1. Eixos (vetores no espaço do osso): r = direita do personagem, u = para cima pela coluna,\n"
	out += "## f = frente. Tabela z[linha y][coluna x] (cm): quanto a pele vai para a frente; -99 = sem tronco ali.\n"
	out += "extends RefCounted\n\n"
	out += "const X0 := %.1f\nconst DX := %.1f\nconst NX := %d\nconst Y0 := %.1f\nconst DY := %.1f\nconst NY := %d\n\n" % [X0, DX, NX, Y0, DY, NY]
	out += "const DATA := {\n"
	for kind in ["m", "f"]:
		var ch: Node3D = load("res://scripts/char.gd").make(kind)
		get_root().add_child(ch)
		for k in 3:
			await process_frame
		var body: MeshInstance3D = null
		for n in ch.find_children("*", "MeshInstance3D", true, false):
			if n.name == "RB_Body":
				body = n
		var sk := body.get_node(body.skeleton) as Skeleton3D
		var skin := body.skin
		var M := []
		var BN := []
		for i in skin.get_bind_count():
			var b := skin.get_bind_bone(i)
			if b < 0:
				b = sk.find_bone(skin.get_bind_name(i))
			M.append(sk.get_bone_global_rest(b) * skin.get_bind_pose(i))
			BN.append(sk.get_bone_name(b))
		var SG := sk.global_transform
		var wb := func(nm: String) -> Vector3:
			return SG * sk.get_bone_global_rest(sk.find_bone(nm)).origin
		var O: Vector3 = wb.call("Spine1")
		var U: Vector3 = (wb.call("Spine2") - wb.call("Spine")).normalized()
		var Fw: Vector3 = ch.global_basis.z.normalized()
		Fw = (Fw - U * U.dot(Fw)).normalized()
		var R := Fw.cross(U).normalized()
		var B1: Basis = (SG * sk.get_bone_global_rest(sk.find_bone("Spine1"))).basis
		var inv := B1.inverse()
		var r_l := (inv * R).normalized()
		var u_l := (inv * U).normalized()
		var f_l := (inv * Fw).normalized()
		var z := []
		for j in NY:
			var row := []
			row.resize(NX)
			row.fill(-99.0)
			z.append(row)
		var src: Mesh = body.get_meta("malha_orig", body.mesh)
		var G := body.global_transform
		var nv := 0
		for si in src.get_surface_count():
			var a := src.surface_get_arrays(si)
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var BB: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var nb := BB.size() / V.size()
			for i in V.size():
				var bw := -1.0
				var bb := -1
				var p := Vector3.ZERO
				for k in nb:
					var w := W[i * nb + k]
					if w > 0.0:
						p += w * ((M[BB[i * nb + k]] as Transform3D) * V[i])
					if w > bw:
						bw = w
						bb = BB[i * nb + k]
				if not (String(BN[bb]) in TRONCO):
					continue
				var d := (G * p - O) * 100.0
				var x := d.dot(R)
				var y := d.dot(U)
				var zz := d.dot(Fw)
				# cada vértice vale para a célula dele e as vizinhas de lado (a malha é rala na beira)
				var cx := int(round((x - X0) / DX))
				var cy := int(round((y - Y0) / DY))
				for ix in range(cx - 1, cx + 2):
					if ix < 0 or ix >= NX or cy < 0 or cy >= NY:
						continue
					if zz > float(z[cy][ix]):
						z[cy][ix] = zz
				nv += 1
		print(kind, ": ", nv, " vértices do tronco; Spine1 a ", snappedf((O - ch.global_position).y * 100.0, 0.1), " cm do chão")
		out += "\t\"%s\": {\n\t\t\"r\": Vector3(%.4f, %.4f, %.4f), \"u\": Vector3(%.4f, %.4f, %.4f), \"f\": Vector3(%.4f, %.4f, %.4f),\n" % [kind, r_l.x, r_l.y, r_l.z, u_l.x, u_l.y, u_l.z, f_l.x, f_l.y, f_l.z]
		out += "\t\t\"z\": [\n"
		for j in NY:
			var cells := PackedStringArray()
			for i in NX:
				cells.append("%.1f" % float(z[j][i]))
			out += "\t\t\t[" + ", ".join(cells) + "],   # y = %d\n" % int(Y0 + DY * j)
			print("  y=%4d " % int(Y0 + DY * j), " ".join(cells))
		out += "\t\t],\n\t},\n"
		ch.queue_free()
		await process_frame
	out += "}\n"
	var f := FileAccess.open("res://scripts/tronco_frente.gd", FileAccess.WRITE)
	f.store_string(out)
	f.close()
	quit()
