## Ferramenta (roda no computador, não vai no jogo): mede o antebraço esquerdo de cada personagem na pose de descanso (sem
## animação: --noanim) e
## grava scripts/antebraco.gd. Para cada fatia do antebraço (do cotovelo ao punho) e cada direção em volta dele, quanto a
## pele (ou a roupa da personagem feminina) vai para fora do eixo do osso. gun.gd usa a tabela para a atadura enrolar
## encostada no braço sem entrar nele.
##   godot --headless --path . -s res://tools/antebraco.gd -- --noanim
extends SceneTree

const NT := 21          # fatias: t = 0 (cotovelo) até 1 (punho)
const NA := 24          # direções em volta do eixo
const JANELA := 0.02    # vértices até essa distância da fatia também contam (fração do antebraço)

func _initialize() -> void:
	Game.init()
	_run()

func _run() -> void:
	var out := "## Gerado por tools/antebraco.gd (não editar à mão): antebraço esquerdo de cada personagem na pose de descanso,\n"
	out += "## no espaço do osso LeftForeArm (unidades do esqueleto). ax = do cotovelo ao punho (o comprimento é o do antebraço),\n"
	out += "## e1/e2 = eixos em volta dele; r[fatia][direção] = quanto a superfície vai para fora do eixo na direção\n"
	out += "## e1 cos(a) + e2 sin(a), a = direção * 360 / NA; fatia t = i / (NT - 1), do cotovelo (0) ao punho (1).\n"
	out += "extends RefCounted\n\nconst NT := %d\nconst NA := %d\n\nconst DATA := {\n" % [NT, NA]
	for kind in ["m", "f"]:
		var ch: Node3D = load("res://scripts/char.gd").make(kind)
		get_root().add_child(ch)
		for k in 3:
			await process_frame
		var sk: Skeleton3D = null
		var meshes: Array = []
		for n in ch.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.skin == null or mi.mesh == null:
				continue
			meshes.append(mi)
			if sk == null:
				sk = mi.get_node(mi.skeleton) as Skeleton3D
		var fa := sk.find_bone("LeftForeArm")
		var BRACO := [sk.find_bone("LeftArm"), fa, sk.find_bone("LeftHand")]
		var hd := sk.find_bone("LeftHand")
		var FA := sk.get_bone_global_pose(fa)
		var inv := FA.affine_inverse()
		var ax: Vector3 = inv * sk.get_bone_global_pose(hd).origin       # do cotovelo ao punho (espaço do osso)
		var L := ax.length()
		var axn := ax / L
		var up_l := (inv.basis * Vector3.UP)
		var e1 := (up_l - axn * up_l.dot(axn)).normalized()
		var e2 := axn.cross(e1).normalized()
		var r := []
		for i in NT:
			var row := []
			row.resize(NA)
			row.fill(0.0)
			r.append(row)
		var nv := 0
		for mi in meshes:
			var skin: Skin = (mi as MeshInstance3D).skin
			var M := []
			var IDS := []
			for i in skin.get_bind_count():
				var b := skin.get_bind_bone(i)
				if b < 0:
					b = sk.find_bone(skin.get_bind_name(i))
				M.append(sk.get_bone_global_pose(b) * skin.get_bind_pose(i))
				IDS.append(b)
			var src: Mesh = (mi as MeshInstance3D).get_meta("malha_orig", (mi as MeshInstance3D).mesh)
			var nm := 0
			for si in src.get_surface_count():
				var a := src.surface_get_arrays(si)
				var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var BB: PackedInt32Array = a[Mesh.ARRAY_BONES]
				var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
				var IX: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				if V.is_empty() or BB.is_empty():
					continue
				var nb := BB.size() / V.size()
				# cada vértice do braço esquerdo no espaço do osso: [t ao longo do antebraço, distância do eixo (vetor)]
				var T := PackedFloat32Array()
				T.resize(V.size())
				var RAD := PackedVector3Array()
				RAD.resize(V.size())
				var ok := PackedByteArray()
				ok.resize(V.size())
				for i in V.size():
					var warm := 0.0
					var p := Vector3.ZERO
					for k in nb:
						var w := W[i * nb + k]
						if w <= 0.0:
							continue
						p += w * ((M[BB[i * nb + k]] as Transform3D) * V[i])
						if int(IDS[BB[i * nb + k]]) in BRACO:
							warm += w
					var q := inv * p
					T[i] = q.dot(axn) / L
					RAD[i] = q - axn * q.dot(axn)
					ok[i] = 1 if (warm >= 0.5 and T[i] > -0.15 and T[i] < 1.15 and RAD[i].length() < L * 0.5) else 0
					if ok[i] == 1:
						nm += 1
				# cada triângulo do antebraço cortado em cada fatia: os pontos do corte vão para a tabela (corte exato, sem
				# depender de ter vértice na fatia)
				var ntri := IX.size() / 3 if not IX.is_empty() else V.size() / 3
				for tri in ntri:
					var id := [IX[tri * 3], IX[tri * 3 + 1], IX[tri * 3 + 2]] if not IX.is_empty() else [tri * 3, tri * 3 + 1, tri * 3 + 2]
					if ok[id[0]] == 0 or ok[id[1]] == 0 or ok[id[2]] == 0:
						continue
					for ti in NT:
						var tc := float(ti) / float(NT - 1)
						var pts: Array = []
						for e in 3:
							var i0: int = id[e]
							var i1: int = id[(e + 1) % 3]
							var t0 := T[i0]
							var t1 := T[i1]
							if absf(t0 - tc) <= JANELA:
								pts.append(RAD[i0])
							if (t0 - tc) * (t1 - tc) < 0.0:
								var k := (tc - t0) / (t1 - t0)
								pts.append(RAD[i0].lerp(RAD[i1], k))
						for rad in pts:
							for aj in NA:
								var ang := TAU * float(aj) / float(NA)
								var s := (rad as Vector3).dot(e1 * cos(ang) + e2 * sin(ang))
								if s > float(r[ti][aj]):
									r[ti][aj] = s
			print(kind, " ", mi.name, ": ", nm, " vértices do antebraço")
			nv += nm
		print(kind, ": antebraço ", snappedf(L, 0.01), " (", snappedf(L * ch.scale.x, 0.001), " m), ", nv, " vértices")
		out += "\t\"%s\": {\n" % kind
		out += "\t\t\"ax\": Vector3(%.4f, %.4f, %.4f), \"e1\": Vector3(%.4f, %.4f, %.4f), \"e2\": Vector3(%.4f, %.4f, %.4f),\n" % [ax.x, ax.y, ax.z, e1.x, e1.y, e1.z, e2.x, e2.y, e2.z]
		out += "\t\t\"r\": [\n"
		for i in NT:
			var cells := PackedStringArray()
			for j in NA:
				cells.append("%.2f" % float(r[i][j]))
			out += "\t\t\t[" + ", ".join(cells) + "],   # t = %.2f\n" % (float(i) / float(NT - 1))
			print("  t=%.2f " % (float(i) / float(NT - 1)), " ".join(cells))
		out += "\t\t],\n\t},\n"
		ch.queue_free()
		await process_frame
	out += "}\n"
	var f := FileAccess.open("res://scripts/antebraco.gd", FileAccess.WRITE)
	f.store_string(out)
	f.close()
	quit()
