extends SceneTree
## Cartão da tela PERSONAGENS (assets/ui/personagens/<id>.png): o personagem da cabeça até logo abaixo do joelho,
## fundo transparente, 416 x 512.
## Uso (precisa de tela; no Linux com xvfb-run):
##   godot --path . --resolution 832x1024 -s res://tools/foto_personagem.gd -- --ch=m [--out=arquivo.png]
## Desenha no dobro do tamanho com antisserrilhado e reduz com a cor ainda multiplicada pelo alfa; no fim divide
## a cor pelo alfa (a borda fica sem contorno escuro ou claro em cima de qualquer fundo).

const W := 416
const H := 512
const TOPO := 50.0                 # px livres em cima da cabeça
const ANIM := "Idle"
const T := 1.0
const GIRO := -12.0                # o personagem um pouco virado (graus)

var vp: SubViewport
var cam: Camera3D
var ch: Node3D
var ch_id := "m"
var destino := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ch="):
			ch_id = a.substr(5)
		if a.begins_with("--out="):
			destino = a.substr(6)
	if destino == "":
		destino = ProjectSettings.globalize_path("res://assets/ui/personagens/%s.png" % ch_id)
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
	env.ambient_light_color = Color(0.8, 0.72, 0.66)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.86, 0.7)
	key.light_energy = 1.4
	key.rotation_degrees = Vector3(-25.0, -30.0, 0.0)
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.75, 0.82, 1.0)
	fill.light_energy = 0.45
	fill.rotation_degrees = Vector3(-10.0, 40.0, 0.0)
	vp.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(1.0, 0.62, 0.35)
	rim.light_energy = 1.6
	rim.rotation_degrees = Vector3(-20.0, 180.0 + 25.0, 0.0)
	vp.add_child(rim)
	cam = Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	ch = DZChar.make(ch_id)
	vp.add_child(ch)
	_foto.call_deferred()


func _foto() -> void:
	ch.rotation_degrees.y = GIRO
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	if ap:
		ap.play(ANIM)
		ap.seek(T, true)
		ap.pause()
	for i in 3:
		await process_frame
	var sk := DZAnim.find_skeleton(ch)
	var X := sk.global_transform
	var head: Vector3 = X * sk.get_bone_global_pose(sk.find_bone("Head")).origin
	var knee: Vector3 = X * sk.get_bone_global_pose(sk.find_bone("LeftLeg")).origin
	var foot: Vector3 = X * sk.get_bone_global_pose(sk.find_bone("LeftFoot")).origin
	var topo := head.y + 0.2                      # alto da cabeça (com cabelo)
	var corte := lerpf(knee.y, foot.y, 0.2)       # logo abaixo do joelho (como o cartão da feminina)
	var vis := (topo - corte) * float(H) / (float(H) - TOPO)
	var meio := topo + TOPO / float(H) * vis - vis * 0.5
	var D := 5.0
	cam.fov = rad_to_deg(2.0 * atan(vis * 0.5 / D))
	cam.look_at_from_position(Vector3(head.x, meio, head.z + D), Vector3(head.x, meio, head.z), Vector3.UP)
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
	print("cartão ", ch_id, " ok: ", destino)
	quit()
