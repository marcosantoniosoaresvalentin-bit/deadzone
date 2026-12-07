## Ferramenta (roda no computador): separa do corpo da moto a parte que vira com o guidão (garfo, para-lama
## da frente, farol, guidão, manoplas e espelhos), para ela girar no eixo da direção no jogo.
## Lê e regrava res://assets/vehicles/moto_body.res e grava moto_steer.res (com a origem no eixo da direção).
## O eixo vai em veh_parts.gd (MOTO_STEER_P e MOTO_STEER_A).
##   godot --headless --path . -s res://tools/split_moto_steer.gd
## (rodar uma vez só: depois o corpo já está sem a frente)
extends SceneTree

const BODY := "res://assets/vehicles/moto_body.res"
const OUT := "res://assets/vehicles/moto_steer.res"
const VP = preload("res://scripts/veh_parts.gd")

## o garfo: z do eixo em cada altura (medido no modelo: inclinação de ~26 graus)
static func axis_z(y: float) -> float:
	return 0.78 - 0.488 * (y - 0.226)

static func is_steer(c: Vector3) -> bool:
	var d := c.z - axis_z(c.y)
	return c.y > 0.3 and (d > -0.03 or (c.y > 0.98 and absf(c.x) > 0.1 and d > -0.25))

func _init() -> void:
	var m: ArrayMesh = load(BODY)
	if m.get_surface_count() != 1 or ResourceLoader.exists(OUT):
		push_error("já separado (ou malha diferente)")
		quit(1)
		return
	var a: Array = m.surface_get_arrays(0)
	var mat := m.surface_get_material(0)
	var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var ib := PackedInt32Array()
	var isr := PackedInt32Array()
	for t in range(0, I.size(), 3):
		var c := (P[I[t]] + P[I[t + 1]] + P[I[t + 2]]) / 3.0
		var dst := isr if is_steer(c) else ib
		dst.append(I[t]); dst.append(I[t + 1]); dst.append(I[t + 2])
	var body := _part(a, ib, Vector3.ZERO)
	var steer := _part(a, isr, VP.MOTO_STEER_P)
	body.surface_set_material(0, mat)
	steer.surface_set_material(0, mat)
	ResourceSaver.save(body, BODY)
	ResourceSaver.save(steer, OUT)
	print("corpo: ", ib.size() / 3, " triângulos; direção: ", isr.size() / 3)
	quit()

## malha só com os triângulos da lista (vértices renumerados), deslocada por -origin
func _part(a: Array, idx: PackedInt32Array, origin: Vector3) -> ArrayMesh:
	var remap := {}
	var order := PackedInt32Array()
	var ni := PackedInt32Array()
	for v in idx:
		if not remap.has(v):
			remap[v] = order.size()
			order.append(v)
		ni.append(remap[v])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		var src = a[k]
		if src == null or k == Mesh.ARRAY_INDEX:
			continue
		var per := 1
		if k == Mesh.ARRAY_TANGENT:
			per = 4
		var dst = src.duplicate()
		dst.resize(order.size() * per)
		for j in order.size():
			for q in per:
				dst[j * per + q] = src[order[j] * per + q]
		if k == Mesh.ARRAY_VERTEX:
			for j in dst.size():
				dst[j] -= origin
		out[k] = dst
	out[Mesh.ARRAY_INDEX] = ni
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return am
