extends SceneTree
## Arte do card de novidades AMIGOS (assets/ui/novidades/amigos.png): o personagem masculino com a camiseta Mira Mortal
## e a calça Sombra Veloz na frente, a personagem feminina um pouco atrás, os dois da cabeça até o joelho, fundo
## transparente, 520 x 640 (o card põe a arte sobre o brilho ciano do painel).
## Uso (precisa de tela; no Linux com xvfb-run):
##   godot --path . --resolution 1040x1280 -s res://tools/foto_amigos.gd -- [--out=arquivo.png]
## Desenha no dobro do tamanho com antisserrilhado e reduz com a cor ainda multiplicada pelo alfa; no fim divide
## a cor pelo alfa (a borda fica sem contorno escuro ou claro em cima de qualquer fundo).

const OF = preload("res://scripts/outfit.gd")

const W := 520
const H := 640
const TOPO := 84.0                 # px livres em cima da cabeça mais alta
const ANIM := "Idle"
const T := 1.0
const QUADROS_PANO := 40           # quadros para o pano assentar antes da foto
## [tipo, x, z, giro em graus]: ele na frente à esquerda, ela atrás à direita, virados um para o outro
const GENTE := [["m", -0.25, 0.12, 14.0], ["f", 0.3, -0.3, -16.0]]

var vp: SubViewport
var cam: Camera3D
var chs: Array[Node3D] = []
var destino := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			destino = a.substr(6)
	if destino == "":
		destino = ProjectSettings.globalize_path("res://assets/ui/novidades/amigos.png")
	Game._hook_skins()      # como no jogo: a malha da feminina (.glb) chega sem o caminho do esqueleto no Godot 4.7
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
	env.ambient_light_color = Color(0.72, 0.76, 0.8)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.88, 0.74)
	key.light_energy = 1.35
	key.rotation_degrees = Vector3(-25.0, -30.0, 0.0)
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.75, 0.85, 1.0)
	fill.light_energy = 0.4
	fill.rotation_degrees = Vector3(-10.0, 40.0, 0.0)
	vp.add_child(fill)
	# contraluz ciano dos dois lados (combina com o brilho do painel do card)
	for yaw in [180.0 + 35.0, 180.0 - 35.0]:
		var rim := DirectionalLight3D.new()
		rim.light_color = Color(0.35, 0.95, 1.0)
		rim.light_energy = 2.2
		rim.rotation_degrees = Vector3(-15.0, float(yaw), 0.0)
		vp.add_child(rim)
	cam = Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	for g in GENTE:
		var c := DZChar.make(String(g[0]))
		vp.add_child(c)
		c.position = Vector3(float(g[1]), 0.0, float(g[2]))
		c.rotation_degrees.y = float(g[3])
		if String(g[0]) == "m":
			OF.apply(c, "camiseta_deadzone")
			OF.apply_pants(c, "calca_jogger_preta")
		chs.append(c)
	_foto.call_deferred()


func _foto() -> void:
	for c in chs:
		var ap: AnimationPlayer = c.get_node_or_null("DZAnim")
		if ap:
			ap.play(ANIM)
			ap.seek(T, true)
			ap.pause()
	for i in QUADROS_PANO:
		await process_frame
	# enquadra: da cabeça mais alta até o joelho de quem está na frente; no meio dos dois na horizontal
	var topo := -INF
	var corte := INF
	var meio_x := 0.0
	var meio_z := 0.0
	for c in chs:
		var sk := DZAnim.find_skeleton(c)
		var X := sk.global_transform
		var head: Vector3 = X * sk.get_bone_global_pose(sk.find_bone("Head")).origin
		var knee: Vector3 = X * sk.get_bone_global_pose(sk.find_bone("LeftLeg")).origin
		topo = maxf(topo, head.y + 0.2)
		corte = minf(corte, knee.y + 0.04)
		meio_x += c.global_position.x / float(chs.size())
		meio_z += c.global_position.z / float(chs.size())
	var vis := (topo - corte) * float(H) / (float(H) - TOPO)
	var meio := topo + TOPO / float(H) * vis - vis * 0.5
	var D := 6.0
	cam.fov = rad_to_deg(2.0 * atan(vis * 0.5 / D))
	cam.look_at_from_position(Vector3(meio_x, meio, meio_z + D), Vector3(meio_x, meio, meio_z), Vector3.UP)
	for i in 4:
		await process_frame
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	# a imagem já vem com a cor multiplicada pelo alfa (fundo transparente preto); reduz assim e só depois divide
	img.resize(W, H, Image.INTERPOLATE_LANCZOS)
	for y in H:
		for x in W:
			var px := img.get_pixel(x, y)
			if px.a > 0.004:
				img.set_pixel(x, y, Color(minf(px.r / px.a, 1.0), minf(px.g / px.a, 1.0), minf(px.b / px.a, 1.0), px.a))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	img.save_png(destino)
	print("card amigos ok: ", destino)
	quit()
