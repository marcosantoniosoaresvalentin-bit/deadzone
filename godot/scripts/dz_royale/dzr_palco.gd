## PALCO 3D DO DZ ROYALE: a janela 3D transparente das telas do DZ ROYALE (baús, armas, veículos e cartões que
## aparecem na interface). Mesma técnica da caixa ganha (caixa_tela.gd _monta_3d): uma SubViewport com mundo próprio
## e fundo transparente, desenhada por um TextureRect com alfa pré-multiplicado. Assim a luz somada dos efeitos
## (alfa 0: feixes, halos, faíscas) clareia o fundo da interface em vez de apagar, e as sombras (cor 0, alfa > 0)
## escurecem o fundo. A SubViewport tem pixels de verdade: cresce com a proporção janela / interface (como o _esc da
## caixa ganha), de 1 a 2 vezes, com um teto de pixels para os celulares mais fracos.
##  - Luz: uma direcional (principal, da frente, um pouco da esquerda e de cima, sem sombra) e uma omni colorida para
##    as revelações (luz_raridade, apagada até ser usada). Luz ambiente baixa e arroxeada. O céu não aparece: serve
##    só para o reflexo do metal (ouro e prata) ter faixas de luz de estúdio (dzr_ceu.gdshader).
##  - raiz: onde os objetos entram (dzr_bau.gd, modelos de prêmio...). limpar() apaga tudo o que está nela.
##  - O tamanho acompanha o Control: se ele mudar de tamanho (âncoras, contêiner), a SubViewport muda junto.
##  - Os enquadramentos (dzr_bau.gd CAMERAS) são feitos para 16:9. Num palco mais estreito o campo de visão abre um
##    pouco (ajuste_aspecto), para a peça não ser cortada dos lados.
## Uso:
##   var palco = load("res://scripts/dz_royale/dzr_palco.gd").new()
##   tela.add_child(palco)
##   palco.position = Vector2(260, 80)
##   palco.montar(Vector2(760, 560))
##   var bau = load("res://scripts/dz_royale/dzr_bau.gd").novo("armas")
##   palco.raiz.add_child(bau)
##   palco.enquadrar(bau.camera_fechado().pos, bau.camera_fechado().alvo, bau.camera_fechado().fov)
##   palco.luz_raridade(Color("FFB43A"), 1.0)      # na revelação (0 apaga)
extends Control

const CEU := preload("res://assets/dz_royale/props/dzr_ceu.gdshader")
const MAX_PX := 1600000.0            # teto de pixels da SubViewport (com MSAA 4x)
const LUZ_POS := Vector3(0.7, 2.0, 1.1)
const ASPECTO_REF := 16.0 / 9.0      # proporção dos enquadramentos

var raiz: Node3D                     # os objetos do palco entram aqui
var escala := 0.0                    # pixels de verdade por ponto da interface (0 = automático, de 1 a 2)
var msaa := Viewport.MSAA_4X         # antes de montar()
## palco mais estreito que 16:9: 0 = só a altura manda (fov vertical puro, a peça pode sair dos lados),
## 1 = a largura de 16:9 sempre cabe (a peça fica menor). Entre os dois, um meio-termo.
var ajuste_aspecto := 0.65:
	set(v):
		ajuste_aspecto = clampf(v, 0.0, 1.0)
		_aplica_fov()
## luz da revelação: dá para animar com tween_property(palco, "forca_raridade", 1.0, 0.5)
var cor_raridade := Color(1.0, 0.71, 0.23):
	set(v):
		cor_raridade = v
		_luz_raridade()
var forca_raridade := 0.0:
	set(v):
		forca_raridade = maxf(v, 0.0)
		_luz_raridade()

var _sv: SubViewport
var _tr: TextureRect
var _cam: Camera3D
var _sol: DirectionalLight3D
var _omni: OmniLight3D
var _env: Environment
var _esc := 1.0
var _fov := 30.0                     # fov pedido (o da câmera pode abrir mais num palco estreito)

## monta o palco com tam (em pontos da interface). Chamar uma vez; depois é só mudar o tamanho do Control.
func montar(tam: Vector2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = tam
	if _sv:
		_ajusta()
		return
	_sv = SubViewport.new()
	_sv.transparent_bg = true
	_sv.own_world_3d = true
	_sv.msaa_3d = msaa
	_sv.gui_disable_input = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sv)
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_CLEAR_COLOR        # transparente (transparent_bg)
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = CEU
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.42, 0.36, 0.56)
	_env.ambient_light_energy = 0.42
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.0
	_env.tonemap_white = 6.0
	we.environment = _env
	_sv.add_child(we)
	# principal: da frente, um pouco da esquerda e de cima, branca levemente quente
	_sol = DirectionalLight3D.new()
	_sol.transform = Transform3D(Basis(), Vector3.ZERO).looking_at(Vector3(0.45, -0.62, -0.64), Vector3.UP)
	_sol.light_color = Color(1.0, 0.96, 0.92)
	_sol.light_energy = 1.55
	_sol.light_specular = 0.7
	_sol.shadow_enabled = false
	_sv.add_child(_sol)
	# revelação: na frente, em cima e um pouco à direita do prêmio (o lado que a principal não pega), na cor da raridade:
	# o prêmio aparece aceso nessa cor (prêmios escuros, como as armas, continuam legíveis)
	_omni = OmniLight3D.new()
	_omni.position = LUZ_POS
	_omni.omni_range = 2.9
	_omni.omni_attenuation = 1.2
	_omni.light_specular = 0.9
	_omni.shadow_enabled = false
	_omni.visible = false
	_sv.add_child(_omni)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_cam.near = 0.05
	_cam.far = 60.0
	_cam.current = true
	_sv.add_child(_cam)
	enquadrar(Vector3(0.0, 1.1, 3.2), Vector3(0.0, 0.45, 0.0), 30.0)
	raiz = Node3D.new()
	raiz.name = "Raiz"
	_sv.add_child(raiz)
	_tr = TextureRect.new()
	_tr.texture = _sv.get_texture()
	_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tr.stretch_mode = TextureRect.STRETCH_SCALE
	_tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := CanvasItemMaterial.new()
	pm.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_tr.material = pm
	add_child(_tr)
	resized.connect(_ajusta)
	_ajusta()

func camera() -> Camera3D:
	return _cam

func viewport() -> SubViewport:
	return _sv

## câmera em pos olhando para alvo, com o campo de visão vertical fov (graus, para um palco 16:9)
func enquadrar(pos: Vector3, alvo: Vector3, fov: float) -> void:
	if _cam == null:
		return
	_fov = clampf(fov, 5.0, 100.0)
	_aplica_fov()
	var d := alvo - pos
	if d.length_squared() < 1e-8:
		return
	var up := Vector3.UP if absf(d.normalized().y) < 0.995 else Vector3.BACK
	_cam.transform = Transform3D(Basis(), pos).looking_at(alvo, up)

## mistura de dois enquadramentos {pos, alvo, fov} (como os de dzr_bau camera_fechado() / camera_aberto()), k de 0 a 1.
## Para animar: create_tween().tween_method(palco.enquadrar_mix.bind(bau.camera_fechado(), bau.camera_aberto()),
##   0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
func enquadrar_mix(k: float, a: Dictionary, b: Dictionary) -> void:
	enquadrar((a.pos as Vector3).lerp(b.pos, k), (a.alvo as Vector3).lerp(b.alvo, k), lerpf(a.fov, b.fov, k))

## luz colorida da revelação (na cor da raridade); forca 0 apaga, 1 é a força normal de revelação.
## pos (opcional): onde a luz fica (padrão LUZ_POS: na frente, em cima e à direita do prêmio; para contorno, atrás:
## Vector3(0, 1.9, -0.8))
func luz_raridade(cor: Color, forca: float, pos := LUZ_POS) -> void:
	if _omni:
		_omni.position = pos
	cor_raridade = cor
	forca_raridade = forca

## apaga todos os objetos da raiz (a câmera, as luzes e o ambiente ficam)
func limpar() -> void:
	if raiz == null:
		return
	for c in raiz.get_children():
		raiz.remove_child(c)
		c.queue_free()
	forca_raridade = 0.0

## onde um ponto 3D (do mundo do palco) aparece neste Control, em pontos da interface (para efeitos 2D por cima)
func ponto_tela(p: Vector3) -> Vector2:
	if _cam == null or not _cam.is_inside_tree():
		return size * 0.5
	return _cam.unproject_position(p) / maxf(_esc, 0.01)

## true se o ponto 3D está na frente da câmera
func na_frente(p: Vector3) -> bool:
	return _cam != null and _cam.is_inside_tree() and not _cam.is_position_behind(p)

## fov da câmera: o pedido, aberto um pouco quando o palco é mais estreito que 16:9 (ajuste_aspecto)
func _aplica_fov() -> void:
	if _cam == null:
		return
	var asp := size.x / maxf(size.y, 1.0)
	var k := maxf(ASPECTO_REF / maxf(asp, 0.1), 1.0)
	var t := tan(deg_to_rad(_fov) * 0.5) * pow(k, ajuste_aspecto)
	_cam.fov = clampf(rad_to_deg(2.0 * atan(t)), 5.0, 100.0)

func _luz_raridade() -> void:
	if _omni == null:
		return
	_omni.light_color = cor_raridade
	_omni.light_energy = forca_raridade * 2.2
	_omni.visible = forca_raridade > 0.005

## tamanho da SubViewport: o do Control vezes a proporção janela / interface (de 1 a 2), com teto de pixels
func _ajusta() -> void:
	if _sv == null:
		return
	var e := escala
	if e <= 0.0:
		var ui_h := 720.0
		if is_inside_tree():
			ui_h = get_viewport().get_visible_rect().size.y
		e = clampf(float(DisplayServer.window_get_size().y) / maxf(ui_h, 1.0), 1.0, 2.0)
	var area := maxf(size.x * size.y, 1.0)
	if area * e * e > MAX_PX:
		e = sqrt(MAX_PX / area)
	_esc = e
	var px := Vector2i(maxi(1, roundi(size.x * e)), maxi(1, roundi(size.y * e)))
	if _sv.size != px:
		_sv.size = px
	_aplica_fov()

func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and _sv:
		_ajusta.call_deferred()
