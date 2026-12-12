extends SceneTree
## Ícones das skins de mochila (scripts/outfit.gd BAGS -> assets/outfit/<id>_icone.png, 256 x 256, fundo transparente):
## a mochila do chão do nível da skin ("lv"), de frente e um pouco virada, com a skin pintada (scripts/mochila.gd).
##   godot --path . --resolution 512x512 -s res://tools/fotos_mochila.gd -- --ids=mochila_trilha,mochila_reator
##   (sem --ids: as skins da loja que ainda não têm ícone; --folha=/caminho.png: só uma folha de conferência com cada
##   skin nos três níveis, sem gravar ícone)
## Desenha no quádruplo do tamanho e reduz com a cor multiplicada pelo alfa (borda limpa), como tools/fotos_roupas.gd.

const OF = preload("res://scripts/outfit.gd")
const MO = preload("res://scripts/mochila.gd")
const ICONE := 256
const GIRO := 0.42                 # a mochila virada (rad): aparece o lado
const CIMA := 0.2                  # a câmera um pouco de cima (rad)

var vp: SubViewport
var cam: Camera3D
var mi: MeshInstance3D


func _initialize() -> void:
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	vp = SubViewport.new()
	vp.size = Vector2i(ICONE * 4, ICONE * 4)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.ambient_light_energy = 0.7
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.5, 0.0)
	sun.light_energy = 1.3
	vp.add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	cam.current = true
	mi = MeshInstance3D.new()
	vp.add_child(mi)
	var ids: Array[String] = []
	var folha := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ids="):
			for s in a.substr(6).split(",", false):
				ids.append(s)
		elif a.begins_with("--folha="):
			folha = a.substr(8)
	if ids.is_empty():
		for id in OF.BAGS:
			if not FileAccess.file_exists("res://assets/outfit/%s_icone.png" % id):
				ids.append(String(id))
	_fotos.call_deferred(ids, folha)


## mochila do nível lv com a skin, enquadrada; devolve a imagem do viewport
func _foto(lv: int, skin: String) -> Image:
	mi.mesh = MO.mesh(lv)
	MO.paint(mi, skin, lv)
	mi.rotation.y = GIRO
	var bb := mi.mesh.get_aabb()
	var c := bb.get_center()
	cam.size = maxf(bb.size.y, bb.size.x) * 1.25
	cam.rotation = Vector3(-CIMA, 0.0, 0.0)
	cam.position = Vector3(0.0, c.y, 0.0) + Vector3(0.0, sin(CIMA), cos(CIMA)) * 3.0
	for i in 12:
		await process_frame
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _fotos(ids: Array[String], folha: String) -> void:
	if folha != "":
		var W := ICONE * 2
		var sheet := Image.create(W * 3, W * maxi(ids.size(), 1), false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.24, 0.25, 0.28, 1.0))
		for k in ids.size():
			var skin := String(OF.BAGS[ids[k]].skin) if OF.BAGS.has(ids[k]) else ids[k]
			for lv in [1, 2, 3]:
				var img: Image = await _foto(lv, skin)
				var r := img.get_used_rect()
				var s := maxi(r.size.x, r.size.y) * 105 / 100
				var quad := Image.create(s, s, false, Image.FORMAT_RGBA8)
				quad.blit_rect(img, r, Vector2i((s - r.size.x) / 2, (s - r.size.y) / 2))
				var lim := _limpa(quad, W, W)
				sheet.blend_rect(lim, Rect2i(0, 0, W, W), Vector2i(W * (lv - 1), W * k))
		sheet.save_png(folha)
		print("FOLHA ", folha)
		quit()
		return
	for id in ids:
		if not OF.BAGS.has(id):
			print("ICONE ? ", id)
			continue
		var B: Dictionary = OF.BAGS[id]
		var img: Image = await _foto(int(B.lv), String(B.skin))
		var r := img.get_used_rect()
		if r.position.x <= 0 or r.position.y <= 0 or r.end.x >= img.get_width() or r.end.y >= img.get_height():
			push_warning("ícone cortado na borda: " + id)
		var s := maxi(r.size.x, r.size.y) * 105 / 100
		var quad := Image.create(s, s, false, Image.FORMAT_RGBA8)
		quad.blit_rect(img, r, Vector2i((s - r.size.x) / 2, (s - r.size.y) / 2))
		_limpa(quad, ICONE, ICONE).save_png("res://assets/outfit/%s_icone.png" % id)
		print("ICONE ", id, " ", r)
	quit()


## reduz com a cor multiplicada pelo alfa e depois divide (borda sem halo escuro)
static func _limpa(img: Image, w: int, h: int) -> Image:
	img.convert(Image.FORMAT_RGBA8)
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	for y in h:
		for x in w:
			var px := img.get_pixel(x, y)
			if px.a > 0.004:
				img.set_pixel(x, y, Color(minf(px.r / px.a, 1.0), minf(px.g / px.a, 1.0), minf(px.b / px.a, 1.0), px.a))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return img
