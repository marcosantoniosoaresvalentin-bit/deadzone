## gera a imagem do mapa visto de cima (só no computador):
## godot res://scenes/Match.tscn -- --spawn=0,0 --mapafoto=arquivo.png
## mapa do Contra Squad: ... -- --contra --csmapa=cs1 --mapahalf=220 --semsombra --mapafoto=arquivo.png
extends Node
const C := Vector2(0, 0)
var HALF := 2100.0
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mapahalf="):
			HALF = float(a.substr(11))
	await get_tree().create_timer(2.0).timeout
	var main = get_parent()
	if main.contra:
		for f in main.contra._fx:      # quadrados das equipes (trocam de lado a cada rodada)
			(f as Node3D).visible = false
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = 0.0
		(g as GeometryInstance3D).visibility_range_begin = 0.0
	if main.zone:
		main.zone.visible = false
	if main.player:
		main.player.visible = false
	if main.get("bots") and main.bots.get("list") != null:
		for b in main.bots.list:            # bots parados nos quadrados (Contra Squad) não aparecem no mapa
			if b.get("n") is Node3D:
				(b.n as Node3D).visible = false
	if main.get("sun") and "--semsombra" in OS.get_cmdline_user_args():
		main.sun.shadow_enabled = false     # mapa pequeno visto de perto: sem os dentes das sombras
	if main.env:
		main.env.fog_enabled = false
		main.env.volumetric_fog_enabled = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = HALF * 2.0
	cam.near = 1.0
	cam.far = 3000.0
	add_child(cam)
	cam.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(C.x, 1500, C.y))
	cam.make_current()
	for i in 20:
		await get_tree().process_frame
	await get_tree().create_timer(1.5).timeout
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mapafoto="):
			get_viewport().get_texture().get_image().save_png(a.substr(11))
	get_tree().quit()
