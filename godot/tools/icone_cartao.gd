extends SceneTree
## Ícones dos cartões (inventário, loja, presentes, prêmio): o cartão 3D de três quartos, um pouco inclinado, fundo
## transparente, um por língua (os textos da frente mudam). --tipo=nome (padrão): CARTÃO DE TROCA DE NOME
## (scripts/cartao_nome.gd); --tipo=sala: CARTÃO CRIAR SALA (scripts/cartao_sala.gd, com o brilho animado parado).
##   godot --path . -s res://tools/icone_cartao.gd -- [--tipo=nome|sala] [--lang=pt,en] [--out=/pasta]
##   (sem --lang: todas as línguas; sem --out: res://assets/ui/cartao_<tipo>_<língua>.png)
## Desenha no triplo do tamanho, recorta o cartão e reduz até caber com uma margem pequena; as bordas meio transparentes
## têm a cor dividida pelo alfa no fim (sem franja escura).

const CN = preload("res://scripts/cartao_nome.gd")
const CS = preload("res://scripts/cartao_sala.gd")
const LG = preload("res://scripts/lang.gd")
const T_SALA := 35.667       # tempo parado do brilho do cartão da sala: cometa na frente do anel e estrela na coroa

const LARG := 384
const ALT := 224

var vp: SubViewport
var card: MeshInstance3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var langs: Array = []
	var out := ""
	var tipo := "nome"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			langs = Array(a.substr(7).split(","))
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--tipo="):
			tipo = a.substr(7)
	if tipo != "nome" and tipo != "sala":
		push_error("tipo de cartão desconhecido: " + tipo)
		quit(1)
		return
	var sc: GDScript = CS if tipo == "sala" else CN
	if langs.is_empty():
		for l in LG.LANGS:
			langs.append(l[0])
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	vp = SubViewport.new()
	vp.size = Vector2i(LARG * 3, ALT * 3)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.4, 0.62)
	sm.sky_horizon_color = Color(0.95, 0.78, 0.62)
	sm.ground_horizon_color = Color(0.5, 0.45, 0.42)
	sm.ground_bottom_color = Color(0.16, 0.15, 0.15)
	sky.sky_material = sm
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, -30, 0)
	sun.light_color = Color(1.0, 0.92, 0.84)
	sun.light_energy = 1.05
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 140, 0)
	fill.light_color = Color(0.6, 0.7, 0.95)
	fill.light_energy = 0.4
	vp.add_child(fill)
	var cam := Camera3D.new()
	cam.fov = 26.0
	vp.add_child(cam)
	cam.position = Vector3(0, 0.1, 2.6)
	cam.look_at(Vector3.ZERO)
	cam.make_current()
	for code in langs:
		LG.ligar(String(code))
		if card:
			card.queue_free()
		card = sc.modelo(get_root())
		card.rotation = Vector3(-0.08, -0.4, 0.07)
		vp.add_child(card)
		await sc.texturas(get_root())
		var fm := card.get_surface_override_material(0) as ShaderMaterial
		if tipo == "sala" and fm:
			fm.set_shader_parameter("t_fixo", T_SALA)
		for i in 4:
			await RenderingServer.frame_post_draw
		var big := vp.get_texture().get_image()
		big.convert(Image.FORMAT_RGBA8)
		var ur := big.get_used_rect()
		var part := big.get_region(ur)
		var k := minf((LARG - 10.0) / ur.size.x, (ALT - 10.0) / ur.size.y)
		var sz := Vector2i(roundi(ur.size.x * k), roundi(ur.size.y * k))
		part.resize(sz.x, sz.y, Image.INTERPOLATE_LANCZOS)
		var img := Image.create(LARG, ALT, false, Image.FORMAT_RGBA8)
		img.blit_rect(part, Rect2i(Vector2i.ZERO, sz), (Vector2i(LARG, ALT) - sz) / 2)
		_desmultiplica(img)
		var arq := "cartao_%s_%s.png" % [tipo, code]
		var path := (out + "/" + arq) if out != "" else ("res://assets/ui/" + arq)
		img.save_png(path)
		print("icone: ", path, " ", img.get_used_rect())
	quit()

## borda meio transparente: a cor veio multiplicada pelo alfa (fundo preto transparente); divide de volta
func _desmultiplica(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.004 and c.a < 0.996:
				img.set_pixel(x, y, Color(minf(1.0, c.r / c.a), minf(1.0, c.g / c.a), minf(1.0, c.b / c.a), c.a))
