## Fotos das skins de pintura das armas (lote 3, scripts/gun_skin.gd "pinta") para a loja e a tela ARMAS: a arma
## pintada de três quartos, cano para a direita, luz de estúdio e fundo transparente, em res://assets/ui/armas/<skin>.png
## (800 x 329, como as fotos das lendárias). Lendária com modelo próprio (SCAR OSSUÁRIO) só quando pedida com --only:
## usa o material do modelo dela.
## uso: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 -s res://tools/fotos_skins_armas.gd
##      [-- --only=skin1,skin2] [--out=pasta]
extends SceneTree

const GunSkin = preload("res://scripts/gun_skin.gd")
const DZModels = preload("res://scripts/models.gd")
const SIZE := Vector2i(800, 329)
const YAW := -70.0            # a boca do cano um pouco para dentro da foto
const PITCH := 13.0           # câmera um pouco por cima

func _initialize() -> void:
	Game.init()
	var keys: Array = []
	for k in GunSkin.SKINS:
		if GunSkin.is_paint(String(k)):
			keys.append(String(k))
	var out := "res://assets/ui/armas/"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			keys = Array(a.substr(7).split(","))
		elif a.begins_with("--out="):
			out = a.substr(6)
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.88, 0.92)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 28, 0)
	key.light_energy = 1.45
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -60, 0)
	fill.light_energy = 0.35
	vp.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-25, 200, 0)
	rim.light_energy = 0.7
	vp.add_child(rim)
	var mi := MeshInstance3D.new()
	mi.rotation_degrees = Vector3(0, YAW, 0)
	vp.add_child(mi)
	var cam := Camera3D.new()
	cam.fov = 18.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	vp.add_child(cam)
	cam.make_current()
	_run(vp, mi, cam, keys, out)

## pontos da caixa da arma na foto (px) com a câmera onde está
func _box(cam: Camera3D, mi: MeshInstance3D) -> Rect2:
	var a: AABB = mi.mesh.get_aabb()
	var r := Rect2()
	for i in 8:
		var p: Vector2 = cam.unproject_position(mi.global_transform * a.get_endpoint(i))
		r = Rect2(p, Vector2.ZERO) if i == 0 else r.expand(p)
	return r

func _run(vp: SubViewport, mi: MeshInstance3D, cam: Camera3D, keys: Array, out: String) -> void:
	await process_frame
	for k in keys:
		var id := String(k)
		var w := String(GunSkin.info(id).w)
		mi.mesh = GunSkin.weapon_mesh(w, id, true)
		var m := GunSkin.material(w, id, true) as ShaderMaterial
		if m == null:
			m = mi.mesh.surface_get_material(0) as ShaderMaterial      # modelo próprio: o material dele
		var sm := m.duplicate() as ShaderMaterial
		sm.set_shader_parameter("clarear", 1.6)       # o aço preto da arma não some no fundo escuro da loja
		var lza = sm.get_shader_parameter("sk_lz_a")
		if lza is Vector4 and (lza as Vector4).x > 0.5:
			# lendária: o desenho do brilho aparece inteiro na foto (sem depender de onde a luz está no instante)
			var lzb: Vector4 = sm.get_shader_parameter("sk_lz_b")
			lzb.x = maxf(lzb.x, 0.55)
			sm.set_shader_parameter("sk_lz_b", lzb)
		mi.material_override = sm
		var c: Vector3 = mi.global_transform * mi.mesh.get_aabb().get_center()
		var dir := Vector3(0, sin(deg_to_rad(PITCH)), cos(deg_to_rad(PITCH)))
		var d := 4.0
		var off := Vector3.ZERO
		# acerta a distância (a arma ocupa a largura toda com folga) e centraliza (duas voltas)
		for it in 3:
			cam.look_at_from_position(c + off + dir * d, c + off, Vector3.UP)
			var r := _box(cam, mi)
			var fx := r.size.x / (float(SIZE.x) * 0.94)
			var fy := r.size.y / (float(SIZE.y) * 0.9)
			d *= maxf(fx, fy)
			cam.look_at_from_position(c + off + dir * d, c + off, Vector3.UP)
			r = _box(cam, mi)
			var dc := r.get_center() - Vector2(SIZE) * 0.5
			var px := 2.0 * d * tan(deg_to_rad(cam.fov) * 0.5) / float(SIZE.y)     # metros por px na distância d
			off += cam.global_transform.basis.x * dc.x * px - cam.global_transform.basis.y * dc.y * px
		cam.look_at_from_position(c + off + dir * d, c + off, Vector3.UP)
		for i in 4:
			await process_frame
		var img := vp.get_texture().get_image()
		img.save_png(out + "%s.png" % id)
		print("FOTO ", id)
	quit()
