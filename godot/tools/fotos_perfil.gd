extends SceneTree
## Fotos de perfil (assets/ui/fotos/foto_0..7.jpg): o personagem masculino em 8 poses, com fundos das artes do jogo.
## Uso (precisa de tela; no Linux com xvfb-run):
##   godot --path . --resolution 800x800 -s res://tools/fotos_perfil.gd   [-- --out=pasta]  (teste fora do jogo)
## O boneco é desenhado com fundo transparente em 1024 px por cima de um recorte desfocado da arte (como numa foto
## com o fundo fora de foco) e a foto é reduzida para 256 px (bordas lisas).

const OUT := "res://assets/ui/fotos/foto_%d.jpg"
const N := 1024
const LADO := 256

## fundo, recorte [x, y, largura, altura] em fração da arte, animação, tempo (s), giro do boneco (graus),
## câmera [giro, altura acima da cabeça, distância], luz principal [giro, inclinação, cor, força],
## contraluz [cor, força], ambiente [cor, força]
const FOTOS := [
	{"bg": "res://assets/ui/lobby_bg.jpg", "rc": [0.33, 0.0, 0.34, 0.62], "an": "IdleLobby", "t": 8.0, "giro": 0.0,
		"cam": [10.0, -0.04, 1.55], "key": [-35.0, -20.0, Color(1.0, 0.82, 0.62), 1.5], "rim": [Color(1.0, 0.6, 0.3), 2.2],
		"amb": [Color(1.0, 0.66, 0.46), 0.45]},
	{"bg": "res://assets/ui/load0.jpg", "rc": [0.62, 0.0, 0.36, 0.7], "an": "IdleLobby", "t": 3.5, "giro": -25.0,
		"cam": [-15.0, -0.03, 1.55], "key": [40.0, -18.0, Color(1.0, 0.8, 0.62), 1.3], "rim": [Color(1.0, 0.55, 0.3), 1.8],
		"amb": [Color(0.75, 0.62, 0.62), 0.45]},
	{"bg": "res://assets/ui/load1.jpg", "rc": [0.0, 0.0, 0.4, 0.8], "an": "Idle", "t": 1.0, "giro": 10.0,
		"cam": [8.0, -0.12, 1.5], "key": [-30.0, -12.0, Color(1.0, 0.8, 0.6), 1.4], "rim": [Color(1.0, 0.62, 0.32), 2.0],
		"amb": [Color(0.95, 0.66, 0.5), 0.45]},
	{"bg": "res://assets/ui/load2.jpg", "rc": [0.40, 0.05, 0.34, 0.6], "an": "IdleLobby", "t": 0.5, "giro": 30.0,
		"cam": [20.0, -0.03, 1.55], "key": [-40.0, -35.0, Color(1.0, 0.96, 0.9), 1.6], "rim": [Color(0.8, 0.9, 1.0), 0.8],
		"amb": [Color(0.66, 0.76, 0.9), 0.55]},
	{"bg": "res://assets/ui/load3.jpg", "rc": [0.30, 0.0, 0.34, 0.6], "an": "Emote_UltimoAcordo", "t": 2.5, "giro": 0.0,
		"cam": [-8.0, -0.04, 1.6], "key": [30.0, -40.0, Color(1.0, 0.97, 0.9), 1.6], "rim": [Color(0.85, 0.92, 1.0), 0.8],
		"amb": [Color(0.66, 0.78, 0.86), 0.55]},
	{"bg": "res://assets/ui/map_br.jpg", "rc": [0.30, 0.0, 0.45, 0.7], "an": "IdleLobby", "t": 11.0, "giro": -12.0,
		"cam": [-6.0, 0.0, 1.55], "key": [-25.0, -45.0, Color(1.0, 0.97, 0.92), 1.6], "rim": [Color(0.8, 0.9, 1.0), 0.7],
		"amb": [Color(0.6, 0.76, 0.9), 0.55]},
	{"bg": "res://assets/ui/map_ilha.jpg", "rc": [0.05, 0.0, 0.5, 0.9], "an": "Run", "t": 0.1, "giro": -35.0,
		"cam": [-28.0, -0.04, 1.55], "key": [45.0, -30.0, Color(1.0, 0.95, 0.88), 1.5], "rim": [Color(0.9, 0.95, 1.0), 0.9],
		"amb": [Color(0.66, 0.8, 0.9), 0.55]},
	{"bg": "res://assets/ui/map_du.jpg", "rc": [0.20, 0.0, 0.5, 0.9], "an": "Emote_UltimoAcordo", "t": 4.5, "giro": 25.0,
		"cam": [24.0, -0.04, 1.55], "key": [-35.0, -30.0, Color(1.0, 0.96, 0.9), 1.5], "rim": [Color(0.85, 0.9, 1.0), 0.9],
		"amb": [Color(0.7, 0.76, 0.86), 0.55]},
]

var vp: SubViewport
var cam: Camera3D
var key: DirectionalLight3D
var rim: DirectionalLight3D
var env: Environment
var ch: Node3D
var destino := ""


func _initialize() -> void:
	destino = ProjectSettings.globalize_path(OUT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			destino = a.substr(6).path_join("foto_%d.jpg")
	vp = SubViewport.new()
	vp.size = Vector2i(N, N)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(vp)
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	vp.add_child(we)
	key = DirectionalLight3D.new()
	vp.add_child(key)
	rim = DirectionalLight3D.new()
	vp.add_child(rim)
	cam = Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.current = true
	ch = DZChar.make("m")
	vp.add_child(ch)
	_fotos.call_deferred()


func _fotos() -> void:
	var ap: AnimationPlayer = ch.get_node_or_null("DZAnim")
	var sk := DZAnim.find_skeleton(ch)
	for i in FOTOS.size():
		var f: Dictionary = FOTOS[i]
		ch.rotation_degrees.y = float(f.giro)
		if ap:
			ap.play(String(f.an))
			ap.seek(float(f.t), true)
			ap.pause()
		await process_frame
		await process_frame
		# câmera olhando a cabeça (a pose muda onde ela fica)
		var head: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin
		var c: Array = f.cam
		var dir := Vector3(sin(deg_to_rad(float(c[0]))), 0.0, cos(deg_to_rad(float(c[0]))))
		var alvo := head + Vector3(0, -0.06, 0)       # a cabeça inteira com folga em cima e o peito embaixo
		cam.look_at_from_position(alvo + dir * float(c[2]) + Vector3(0, float(c[1]), 0), alvo + Vector3(0, float(c[1]) * 0.3, 0), Vector3.UP)
		var k: Array = f.key
		key.rotation_degrees = Vector3(float(k[1]), float(c[0]) + float(k[0]), 0)
		key.light_color = k[2]
		key.light_energy = float(k[3])
		var r: Array = f.rim
		rim.rotation_degrees = Vector3(-20.0, float(c[0]) + 180.0 + 25.0, 0)    # por trás, um pouco de lado
		rim.light_color = r[0]
		rim.light_energy = float(r[1])
		var a: Array = f.amb
		env.ambient_light_color = a[0]
		env.ambient_light_energy = float(a[1])
		for w in 4:
			await process_frame
		var boneco := vp.get_texture().get_image()
		boneco.convert(Image.FORMAT_RGBA8)
		# junta no tamanho grande e só depois reduz: reduzir o boneco transparente deixava um contorno claro
		var foto := _fundo(String(f.bg), f.rc)
		foto.resize(N, N, Image.INTERPOLATE_BILINEAR)
		foto.blend_rect(boneco, Rect2i(0, 0, N, N), Vector2i.ZERO)
		foto.resize(LADO, LADO, Image.INTERPOLATE_LANCZOS)
		foto.convert(Image.FORMAT_RGB8)
		foto.save_jpg(destino % i, 0.88)
		print("foto ", i, " ok")
	quit()


## recorte da arte, quadrado de 256 px e desfocado
func _fundo(path: String, rc: Array) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var rw := int(float(rc[2]) * w)
	var rh := int(float(rc[3]) * h)
	var s := mini(rw, rh)
	var x := int(float(rc[0]) * w) + (rw - s) / 2
	var y := int(float(rc[1]) * h) + (rh - s) / 2
	var out := img.get_region(Rect2i(x, y, s, s))
	out.resize(LADO, LADO, Image.INTERPOLATE_LANCZOS)
	# reduz pela metade até 64 px e volta dobrando: desfoque suave, sem quadriculado
	var t := LADO
	while t > 64:
		t /= 2
		out.resize(t, t, Image.INTERPOLATE_BILINEAR)
	while t < LADO:
		t *= 2
		out.resize(t, t, Image.INTERPOLATE_BILINEAR)
	return out
