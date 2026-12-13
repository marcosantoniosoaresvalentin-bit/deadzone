extends SceneTree
## Ilustração do card DEAD PASS das novidades (assets/ui/novidades/passe.png): o personagem pendurado no
## paraquedas aberto, visto de baixo e de frente, fundo transparente, 520 x 640.
## Uso (precisa de tela; no Linux com xvfb-run):
##   godot --path . --resolution 1040x1280 -s res://tools/foto_novidade_passe.gd -- [--ch=m] [--skin=id]
##        [--cores=RRGGBB,RRGGBB] [--cam=x,y,z] [--alvo=x,y,z] [--fov=graus] [--out=arquivo.png]
## --cores: faixas e fundo do velame quando não tem skin (o padrão é o preto e dourado do DEAD PASS)
## Desenha no dobro do tamanho com antisserrilhado e reduz com a cor ainda multiplicada pelo alfa; no fim divide
## a cor pelo alfa (a borda fica sem contorno escuro ou claro em cima do fundo do card).

const W := 520
const H := 640
const DZChute = preload("res://scripts/chute.gd")
const Outfit := preload("res://scripts/outfit.gd")
const ROUPA := ["camiseta_deadzone", "coturno_mata_fechada", "calca_exercito"]   # do passe da temporada 1

var vp: SubViewport
var cam: Camera3D
var ch: Node3D
var chute: Node3D
var ch_id := "m"
var skin_id := ""
var cores := [Color("0b0b0f"), Color("c9a10c")]
var cam_pos := Vector3(0.0, 1.4, 3.8)
var alvo := Vector3(0.0, 3.6, 0.0)
var fov := 78.0
var destino := ""


func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ch="):
			ch_id = a.substr(5)
		elif a.begins_with("--skin="):
			skin_id = a.substr(7)
		elif a.begins_with("--cores="):
			var cc := a.substr(8).split(",")
			cores = [Color(cc[0]), Color(cc[1])]
		elif a.begins_with("--cam="):
			cam_pos = _v3(a.substr(6))
		elif a.begins_with("--alvo="):
			alvo = _v3(a.substr(7))
		elif a.begins_with("--fov="):
			fov = float(a.substr(6))
		elif a.begins_with("--out="):
			destino = a.substr(6)
	if destino == "":
		destino = ProjectSettings.globalize_path("res://assets/ui/novidades/passe.png")
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))     # fundo preto transparente: cor x alfa
	vp = SubViewport.new()
	vp.size = Vector2i(W * 2, H * 2)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.74, 0.7)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.88, 0.74)
	key.light_energy = 1.4
	key.rotation_degrees = Vector3(-20.0, -25.0, 0.0)
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.75, 0.82, 1.0)
	fill.light_energy = 0.5
	fill.rotation_degrees = Vector3(15.0, 40.0, 0.0)       # de baixo: clareia o rosto e o lado de baixo do velame
	vp.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(1.0, 0.62, 0.35)
	rim.light_energy = 1.4
	rim.rotation_degrees = Vector3(-20.0, 180.0 + 25.0, 0.0)
	vp.add_child(rim)
	cam = Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	ch = DZChar.make(ch_id)
	vp.add_child(ch)
	Outfit.apply(ch, ROUPA[0])
	Outfit.apply_shoes(ch, ROUPA[1])
	Outfit.apply_pants(ch, ROUPA[2])
	chute = DZChute.new()
	chute.scale = Vector3.ONE * 0.82          # como no jogo (player.gd / bots.gd)
	vp.add_child(chute)
	_foto.call_deferred()


func _foto() -> void:
	chute.call("skin", skin_id)
	if skin_id == "":
		chute.call("colors", cores[0], cores[1])
	chute.call("open", 0.0)
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	if ap:
		ap.play("ChuteHang")
		ap.seek(0.6, true)
		ap.pause()
	# velame abrindo até o fim (1,6 s) e parado no ar, preso no ombro como no jogo
	for i in 75:
		chute.call("update", 1.0 / 30.0, ch.position + Vector3(0, 1.55, 0), 0.0, 0.0, 0.0)
	for i in 3:
		await process_frame
	cam.fov = fov
	cam.look_at_from_position(cam_pos, alvo, Vector3.UP)
	for i in 4:
		await process_frame
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	# a imagem já vem com a cor multiplicada pelo alfa (fundo transparente preto); reduz assim e só depois divide
	img.resize(W, H, Image.INTERPOLATE_LANCZOS)
	for y in H:
		for x in W:
			var c := img.get_pixel(x, y)
			if c.a > 0.004:
				img.set_pixel(x, y, Color(minf(c.r / c.a, 1.0), minf(c.g / c.a, 1.0), minf(c.b / c.a, 1.0), c.a))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	img.save_png(destino)
	print("passe ok: ", destino)
	quit()
