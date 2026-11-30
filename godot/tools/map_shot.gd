## gera a imagem do mapa visto de cima (só no computador):
## godot res://scenes/Match.tscn -- --spawn=0,0 --mapafoto=arquivo.png
extends Node
const C := Vector2(0, 0)
const HALF := 2100.0
func _ready() -> void:
	await get_tree().create_timer(2.0).timeout
	var main = get_parent()
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = 0.0
		(g as GeometryInstance3D).visibility_range_begin = 0.0
	if main.zone:
		main.zone.visible = false
	if main.player:
		main.player.visible = false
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
