extends SceneTree
## Fotos das roupas (scripts/outfit.gd) no personagem masculino (e dos acessórios do rosto: óculos e máscaras).
## Ícones da loja e do vestuário (assets/outfit/<id>_icone.png, 256 x 256, fundo transparente): só a peça (o corpo some),
## de frente, câmera ortográfica, o pano assentado na pose parada.
##   godot --path . --resolution 512x512 -s res://tools/fotos_roupas.gd -- [--ids=id1,id2] [--todos]
##   (sem --ids: só as peças da loja que ainda não têm ícone; --todos: todas as da loja)
## Conferir uma combinação no corpo (frente, costas, lado e três quartos numa imagem só):
##   godot --path . --resolution 512x512 -s res://tools/fotos_roupas.gd -- --corpo=camiseta_id,calca_id --out=/caminho/foto.png
## Desenha no dobro do tamanho e reduz com a cor ainda multiplicada pelo alfa; no fim divide a cor pelo alfa (borda limpa).

const OF = preload("res://scripts/outfit.gd")

const ICONE := 256
const ANIM := "Idle"
const T := 0.5
const QUADROS_PANO := 40           # quadros para o pano assentar antes da foto
const GIRO := 0.35                 # o personagem um pouco virado (rad): a peça ganha volume no ícone
## óculos e máscaras: quanto o personagem vira (rad) e a câmera olhando um pouco de cima (rad): as hastes e o nó
## ficam encurtados atrás da peça
const GIRO_ROSTO := {"oculos": -0.12, "mascara": 0.42, "calcado": -1.0}
const CIMA_ROSTO := {"oculos": 0.24, "mascara": 0.12, "calcado": 0.45}

var vp: SubViewport
var cam: Camera3D
var ch: Node3D
var perto := false                 # --perto: as fotos do --corpo só do rosto (acessórios)


func _initialize() -> void:
	Game._hook_skins()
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
	vp.add_child(cam)
	cam.current = true
	var kind := "f" if "--f" in OS.get_cmdline_user_args() else "m"
	perto = "--perto" in OS.get_cmdline_user_args()
	ch = DZChar.make(kind)
	vp.add_child(ch)
	var corpo := ""
	var out := ""
	var ids: Array[String] = []
	var todos := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--corpo="):
			corpo = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--ids="):
			for s in a.substr(6).split(",", false):
				ids.append(s)
		elif a == "--todos":
			todos = true
	if corpo != "":
		_corpo.call_deferred(corpo.split(","), out)
		return
	if ids.is_empty():
		for D in [OF.SHIRTS, OF.PANTS, OF.SETS, OF.ACESS, OF.SHOES]:
			for id in D:
				var it: Dictionary = D[id]
				if not (it.has("price") or it.has("dz")) or it.has("set"):
					continue
				if todos or not FileAccess.file_exists("res://assets/outfit/%s_icone.png" % id):
					ids.append(String(id))
	_icones.call_deferred(ids)


func _pose() -> void:
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	if ap and ap.has_animation(ANIM):
		ap.play(ANIM)
		ap.seek(T, true)
		ap.pause()


func _vestir(id: String) -> String:
	OF.apply(ch, OF.NU)            # NU: sem a roupa de iniciante (DZChar.make já veste) — só a peça da foto
	OF.apply_pants(ch, OF.NU)
	OF.apply_acc(ch, "oculos", "")
	OF.apply_acc(ch, "mascara", "")
	OF.apply_shoes(ch, "")
	if OF.SHOES.has(id):
		OF.apply_shoes(ch, id)
		return "calcado"
	if OF.ACESS.has(id):
		OF.apply_acc(ch, String(OF.ACESS[id].slot), id)
		return String(OF.ACESS[id].slot)
	if OF.SHIRTS.has(id):
		OF.apply(ch, id)
		return "shirt"
	if OF.PANTS.has(id):
		OF.apply_pants(ch, id)
		return "pants"
	if OF.SETS.has(id):
		OF.apply(ch, String(OF.SETS[id].top))
		OF.apply_pants(ch, String(OF.SETS[id].bottom))
		return "set"
	return ""


## imagem do viewport reduzida à metade com a cor multiplicada pelo alfa e depois dividida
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


func _icones(ids: Array[String]) -> void:
	ch.rotation.y = GIRO
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	for id in ids:
		var tipo := _vestir(id)
		if tipo == "":
			print("ICONE ? ", id)
			continue
		_pose()
		for n in ch.find_children("*", "MeshInstance3D", true, false):
			n.visible = n.name in ["Camiseta", "Calca", "Oculos", "Mascara", "Calcado"]
		# acessório do rosto: mais virado (aparecem as hastes, o nó da bandana, os filtros)
		ch.rotation.y = float(GIRO_ROSTO.get(tipo, GIRO))
		if OF.info(id).get("icone_costas", false):        # o desenho principal está nas costas (Tigre Bordado)
			ch.rotation.y = PI - GIRO
		# altura do centro e tamanho do quadro (m) por tipo de peça, com folga: a foto é recortada na peça depois
		var hy: Array = {"shirt": [1.25, 0.9], "pants": [0.6, 1.35], "set": [0.9, 1.95], "oculos": [1.66, 0.34], "mascara": [1.6, 0.4], "calcado": [0.1, 0.75]}[tipo]
		cam.size = float(hy[1])
		var cima := float(CIMA_ROSTO.get(tipo, 0.0))
		cam.position = Vector3(0.0, float(hy[0]) + 3.0 * sin(cima), 3.0 * cos(cima))
		cam.rotation = Vector3(-cima, 0.0, 0.0)
		for i in QUADROS_PANO:
			await process_frame
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var r := img.get_used_rect()
		if r.position.x <= 0 or r.position.y <= 0 or r.end.x >= img.get_width() or r.end.y >= img.get_height():
			push_warning("ícone cortado na borda: " + id)
		var s := maxi(r.size.x, r.size.y) * 105 / 100
		var quad := Image.create(s, s, false, Image.FORMAT_RGBA8)
		quad.blit_rect(img, r, Vector2i((s - r.size.x) / 2, (s - r.size.y) / 2))
		_limpa(quad, ICONE, ICONE).save_png("res://assets/outfit/%s_icone.png" % id)
		print("ICONE ", id, " ", r)
	quit()


func _corpo(pecas: PackedStringArray, out: String) -> void:
	for p in pecas:
		if OF.SHIRTS.has(p):
			OF.apply(ch, p)
		elif OF.PANTS.has(p):
			OF.apply_pants(ch, p)
		elif OF.SETS.has(p):
			OF.apply(ch, String(OF.SETS[p].top))
			OF.apply_pants(ch, String(OF.SETS[p].bottom))
		elif OF.SHOES.has(p):
			OF.apply_shoes(ch, p)
		elif OF.ACESS.has(p):
			OF.apply_acc(ch, String(OF.ACESS[p].slot), p)
	_pose()
	for i in QUADROS_PANO:
		await process_frame
	cam.fov = 32.0
	var W := 400 if perto else 340
	var H := 400 if perto else 600
	vp.size = Vector2i(W * 2, H * 2)
	var folha := Image.create(W * 4, H, false, Image.FORMAT_RGBA8)
	folha.fill(Color(0.24, 0.25, 0.28, 1.0))
	var alvo := Vector3(0.0, 1.6, 0.03) if perto else Vector3(0.0, 0.92, 0.0)
	var dist := 0.72 if perto else 3.6
	var k := 0
	var giros := [0.0, -35.0, 90.0, 160.0] if perto else [0.0, 180.0, 90.0, -35.0]
	for giro in giros:       # frente, costas, lado esquerdo dele, três quartos (perto: frente, 3/4, lado, atrás)
		var a := deg_to_rad(float(giro))
		cam.look_at_from_position(alvo + Vector3(sin(a), 0.1, cos(a)) * dist, alvo, Vector3.UP)
		for i in 3:
			await process_frame
		var img := _limpa(vp.get_texture().get_image(), W, H)
		folha.blend_rect(img, Rect2i(0, 0, W, H), Vector2i(W * k, 0))
		k += 1
	if out == "":
		out = OS.get_user_data_dir() + "/fotos_roupas.png"
	folha.save_png(out)
	print("CORPO ", ",".join(pecas), " -> ", out)
	quit()
