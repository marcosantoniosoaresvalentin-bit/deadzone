## Ferramenta (roda no computador, não vai no jogo): escadas que terminam abaixo do piso de cima (ex.: guaritas,
## o último lance para no 28,22 e o piso da cabine está em 28,96 — o jogador trava no último degrau).
## Para cada rampa de res://map/ramps.json, procura o piso logo depois da ponta de cima; se ele estiver um
## pouco acima (15 cm a 1,3 m), sobe a ponta da rampa até ele (se a inclinação continuar andável).
## uso: xvfb-run godot --path . --rendering-driver opengl3 -s res://tools/fix_ramps.gd [-- só_relatório]
extends SceneTree

const RAMPS := "res://map/ramps.json"
const MAX_SLOPE := 44.0

var step := 0
var map: Node3D
var report_only := false

func _init() -> void:
	report_only = "só_relatório" in OS.get_cmdline_user_args()
	map = load("res://scripts/map.gd").new()
	root.add_child(map)
	map.build()

func _process(_d: float) -> bool:
	step += 1
	if step < 4:
		return false
	var space := map.get_world_3d().direct_space_state
	var L: Array = JSON.parse_string(FileAccess.get_file_as_string(RAMPS))
	var fixed := 0
	var steep := 0
	for r in L:
		var ax: int = r[4]
		var a0: float = r[5]
		var a1: float = r[6]
		var y0: float = r[7]
		var y1: float = r[8]
		if absf(a1 - a0) < 0.3 or absf(y1 - y0) < 0.3:
			continue
		# ponta de cima
		var a_top: float = a0 if y0 > y1 else a1
		var a_bot: float = a1 if y0 > y1 else a0
		var y_top := maxf(y0, y1)
		var y_bot := minf(y0, y1)
		var dirv := signf(a_top - a_bot)
		var best := -1.0
		# alguns pontos na largura da escada, 0,35 m depois da ponta
		var c0: float = (r[2] + r[3]) * 0.5 if ax == 0 else (r[0] + r[1]) * 0.5
		var w: float = (r[3] - r[2]) if ax == 0 else (r[1] - r[0])
		var hits := 0
		var hy := 0.0
		for f in [-0.3, 0.0, 0.3]:
			var along: float = a_top + dirv * 0.35
			var across: float = c0 + f * w
			var p := Vector3(along, 0, across) if ax == 0 else Vector3(across, 0, along)
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, y_top + 1.5, 0), p + Vector3(0, y_top + 0.05, 0))
			var h := space.intersect_ray(q)
			if h.is_empty() or (h.normal as Vector3).y < 0.7:
				continue
			var yy: float = (h.position as Vector3).y
			if yy - y_top > 0.15 and yy - y_top < 1.3:
				hits += 1
				hy = maxf(hy, yy)
		if hits < 2:
			continue
		var run := absf(a1 - a0)
		var slope := rad_to_deg(atan2(hy - y_bot, run))
		if slope > MAX_SLOPE:
			steep += 1
			print("íngreme demais (", snappedf(slope, 0.1), "): ", r)
			continue
		print("sobe ponta ", snappedf(y_top, 0.01), " -> ", snappedf(hy, 0.01), " em ", r)
		if y0 > y1:
			r[7] = snappedf(hy, 0.001)
		else:
			r[8] = snappedf(hy, 0.001)
		fixed += 1
	print("RAMPAS corrigidas ", fixed, " íngremes ", steep)
	if not report_only:
		var f := FileAccess.open(RAMPS, FileAccess.WRITE)
		f.store_string(JSON.stringify(L))
		f.close()
	return true
