extends SceneTree
## Fotos dos chaveiros (assets/chaveiros/<id>.res com a corrente de cima):
##  - ícones: assets/chaveiros/<id>_icone.png (256 x 256, fundo transparente), o chaveiro pendurado e um pouco virado;
##  - folha de conferência (--folha=/caminho.png): cada chaveiro de frente e virado, grande, fundo cinza.
##   godot --path . --resolution 512x512 -s res://tools/fotos_chaveiros.gd -- --ids=plaqueta,dado [--folha=/x.png]
##   (sem --ids: todos os chaveiros que existem em assets/chaveiros)
## --ouro=a,b: esses usam a corrente dourada (top). --tempo=s: espera s segundos antes (efeitos animados).

const DIR := "res://assets/chaveiros/"
const ICONE := 256
const CORRENTE := 0.040

var vp: SubViewport
var cam: Camera3D
var raiz: Node3D
var ouro: Array = []
var espera := 0.3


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
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.55, 0.65, 0.85)
	sm.sky_horizon_color = Color(0.85, 0.85, 0.88)
	sm.ground_bottom_color = Color(0.25, 0.22, 0.2)
	sm.ground_horizon_color = Color(0.6, 0.58, 0.55)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 0.55, 0.0)
	sun.light_energy = 1.25
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(-0.2, -2.4, 0.0)
	fill.light_energy = 0.45
	vp.add_child(fill)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	cam.current = true
	raiz = Node3D.new()
	vp.add_child(raiz)
	var ids: Array[String] = []
	var folha := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ids="):
			for s in a.substr(6).split(",", false):
				ids.append(s)
		elif a.begins_with("--folha="):
			folha = a.substr(8)
		elif a.begins_with("--ouro="):
			ouro = Array(a.substr(7).split(",", false))
		elif a.begins_with("--tempo="):
			espera = float(a.substr(8))
	if ids.is_empty():
		for f in DirAccess.get_files_at(DIR):
			if f.ends_with(".res") and not f.begins_with("corrente_"):
				ids.append(f.get_basename())
	_fotos.call_deferred(ids, folha)


## monta o chaveiro pendurado (corrente em cima, pingente embaixo) virado giro (rad)
func _monta(id: String, giro: float) -> AABB:
	for c in raiz.get_children():
		raiz.remove_child(c)
		c.free()
	var pm: Mesh = load(DIR + id + ".res")
	var cm: Mesh = load(DIR + ("corrente_ouro.res" if id in ouro else "corrente_prata.res"))
	var a := MeshInstance3D.new()
	a.mesh = cm
	raiz.add_child(a)
	var b := MeshInstance3D.new()
	b.mesh = pm
	b.position = Vector3(0, -CORRENTE, 0)
	raiz.add_child(b)
	raiz.rotation = Vector3(0, giro, 0)
	var bb := cm.get_aabb().merge(AABB(pm.get_aabb().position + Vector3(0, -CORRENTE, 0), pm.get_aabb().size))
	return bb


func _foto(id: String, giro: float, so_pingente := false) -> Image:
	var bb := _monta(id, giro)
	if so_pingente:
		(raiz.get_child(0) as Node3D).visible = false
		var pm: Mesh = load(DIR + id + ".res")
		bb = AABB(pm.get_aabb().position + Vector3(0, -CORRENTE, 0), pm.get_aabb().size)
	var c := bb.get_center()
	cam.size = maxf(bb.size.y, maxf(bb.size.x, bb.size.z)) * 1.18
	cam.rotation = Vector3(-0.12, 0.0, 0.0)
	cam.position = Vector3(0.0, c.y, 0.0) + Vector3(0.0, sin(0.12), cos(0.12)) * 1.0
	cam.near = 0.01
	cam.far = 3.0
	var t0 := Time.get_ticks_msec()
	for i in 8:
		await process_frame
	while Time.get_ticks_msec() - t0 < int(espera * 1000.0):
		await process_frame
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _quadrado(img: Image, lado: int) -> Image:
	var r := img.get_used_rect()
	if r.size.x <= 0:
		return Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var s := maxi(r.size.x, r.size.y) * 106 / 100
	var q := Image.create(s, s, false, Image.FORMAT_RGBA8)
	q.blit_rect(img, r, Vector2i((s - r.size.x) / 2, (s - r.size.y) / 2))
	return _limpa(q, lado, lado)


func _fotos(ids: Array[String], folha: String) -> void:
	if folha != "":
		var W := 300
		var por := 3
		var linhas := int(ceil(ids.size() / float(por)))
		var sheet := Image.create(W * 3 * por, (W + 26) * maxi(linhas, 1), false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.32, 0.34, 0.37, 1.0))
		for k in ids.size():
			var x0 := (k % por) * W * 3
			var y0 := (k / por) * (W + 26) + 26
			var vistas := [[0.0, false], [0.75, false], [-0.5, true]]
			for v in vistas.size():
				var img: Image = await _foto(ids[k], float(vistas[v][0]), bool(vistas[v][1]))
				var q := _quadrado(img, W - 8)
				sheet.blend_rect(q, Rect2i(0, 0, W - 8, W - 8), Vector2i(x0 + v * W + 4, y0))
			# faixa do nome (sem fonte: só um bloco de cor por chaveiro para separar)
			sheet.fill_rect(Rect2i(x0 + 4, y0 - 22, W * 3 - 8, 18), Color(0.18, 0.19, 0.21, 1.0))
			print("FOLHA %d %s" % [k, ids[k]])
		sheet.save_png(folha)
		print("FOLHA ", folha)
		quit()
		return
	for id in ids:
		var img: Image = await _foto(id, 0.35)
		var r := img.get_used_rect()
		if r.position.x <= 0 or r.position.y <= 0 or r.end.x >= img.get_width() or r.end.y >= img.get_height():
			push_warning("ícone cortado na borda: " + id)
		_quadrado(img, ICONE).save_png(DIR + "%s_icone.png" % id)
		print("ICONE ", id, " ", r)
	quit()


## reduz e acerta a cor da borda (sem halo escuro)
## A leitura do viewport transparente já vem pré-multiplicada (cor misturada sobre o preto) e as peças
## aditivas (brilhos) escrevem cor acima do alfa. Então: reduz no espaço pré-multiplicado e, em cada pixel,
## usa a = max(a, r, g, b) e cor = rgb / a — o brilho fica com a cor cheia em vez de escuro.
static func _limpa(img: Image, w: int, h: int) -> Image:
	img.convert(Image.FORMAT_RGBA8)
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	for y in h:
		for x in w:
			var px := img.get_pixel(x, y)
			var a := maxf(px.a, maxf(px.r, maxf(px.g, px.b)))
			if a > 0.004:
				img.set_pixel(x, y, Color(minf(px.r / a, 1.0), minf(px.g / a, 1.0), minf(px.b / a, 1.0), minf(a, 1.0)))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return img
