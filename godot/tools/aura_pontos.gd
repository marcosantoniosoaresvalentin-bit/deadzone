## Pontos de onde saem as partículas das lendárias de pintura (scripts/gun_skin.gd _aura_build): em cada arma, pontos
## na superfície das peças pintadas de corpo e guarnição (papel 1 e 2 do SK_PAPEL do shader da arma), sorteados pela
## área dos triângulos, com a normal para fora. Escreve res://scripts/gun_aura_pts.gd.
## uso: godot --headless --path . -s res://tools/aura_pontos.gd
extends SceneTree

const DZModels = preload("res://scripts/models.gd")
const N := 32

func _initialize() -> void:
	var out := "## Pontos das partículas das lendárias de pintura (gerado por tools/aura_pontos.gd, não editar à mão): por arma,\n"
	out += "## posição e normal (no modelo) alternadas, sorteadas pela área das peças pintadas de corpo e guarnição.\n"
	out += "extends RefCounted\n\nconst P := {\n"
	for w in DZModels.OWN_GUNS:
		var ms: ArrayMesh = DZModels.weapon_bare(String(w), true)   # lendárias de pintura: sem alça e massa
		var sh: Shader = (ms.surface_get_material(0) as ShaderMaterial).shader
		var papel := _papel(sh.code)
		var A := ms.surface_get_arrays(0)
		var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
		var C: PackedColorArray = A[Mesh.ARRAY_COLOR]
		var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
		if I.is_empty():
			I = PackedInt32Array(range(V.size()))
		var tris := []
		var acc := PackedFloat64Array()
		var tot := 0.0
		for t in range(0, I.size(), 3):
			var a := I[t]
			var b := I[t + 1]
			var c := I[t + 2]
			var id := clampi(int(C[a].r * 15.0 + 0.5), 0, 15)
			var pp := int(papel[id]) if id < papel.size() else 0
			if pp != 1 and pp != 2:
				continue
			var ar := (V[b] - V[a]).cross(V[c] - V[a]).length() * 0.5
			if ar <= 0.0:
				continue
			tot += ar
			tris.append([a, b, c])
			acc.append(tot)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(String(w)) & 0x7fffffff
		var pts := []
		for k in N:
			var r := rng.randf() * tot
			var j := acc.bsearch(r)
			j = mini(j, tris.size() - 1)
			var T: Array = tris[j]
			var u := rng.randf()
			var v := rng.randf()
			if u + v > 1.0:
				u = 1.0 - u
				v = 1.0 - v
			var pa: Vector3 = V[T[0]]
			var pb: Vector3 = V[T[1]]
			var pc: Vector3 = V[T[2]]
			var p := pa + (pb - pa) * u + (pc - pa) * v
			var n := (pb - pa).cross(pc - pa).normalized()
			# a normal do triângulo pode vir para dentro: aponta para fora do eixo da arma (centro da caixa)
			var ctr := ms.get_aabb().get_center()
			if n.dot(p - Vector3(ctr.x, ctr.y, p.z)) < 0.0:
				n = -n
			pts.append("Vector3(%.4f, %.4f, %.4f), Vector3(%.3f, %.3f, %.3f)" % [p.x, p.y, p.z, n.x, n.y, n.z])
		out += "\t\"%s\": [%s],\n" % [w, ", ".join(pts)]
		print(w, " tris ", tris.size(), " area ", snappedf(tot, 0.0001))
	out += "}\n"
	var f := FileAccess.open("res://scripts/gun_aura_pts.gd", FileAccess.WRITE)
	f.store_string(out)
	f.close()
	quit()

## SK_PAPEL[16] do código do shader da arma
func _papel(code: String) -> Array:
	var i := code.find("SK_PAPEL[16] = int[16](")
	if i < 0:
		return []
	var j := code.find(")", i + 23)
	var r := []
	for s in code.substr(i + 23, j - i - 23).split(","):
		r.append(int(s.strip_edges()))
	return r
