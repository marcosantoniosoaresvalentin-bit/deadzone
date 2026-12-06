## Efeito da granada atordoante em quem está perto (preso no jogador):
##  - cegueira: tela toda branca no começo e depois vai clareando aos poucos (mais tempo quanto mais perto);
##  - surdez: no começo só se ouve o zumbido; aos poucos os sons do jogo (passos, tiros) voltam, primeiro
##    abafados e baixos, até ficarem normais, e o zumbido some junto.
## Para abafar o jogo sem abafar o zumbido, os sons do jogo passam por um barramento próprio ("Mundo", com
## filtro e volume, que vai para o "Master"); o zumbido toca direto no "Master". Todo som novo que nasce no
## barramento padrão é mandado para o "Mundo" (node_added) enquanto este nó existe.
extends CanvasLayer

var blind_T := 0.0
var blind_t := 0.0
var deaf_T := 0.0
var deaf_t := 0.0
var player
var _rect: ColorRect
var _ring: AudioStreamPlayer
var _lp: AudioEffectLowPassFilter
static var _tone: AudioStreamWAV
const BUS := &"Mundo"

func _ready() -> void:
	layer = -1                 # por cima do 3D, por baixo do HUD (os botões continuam à vista)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color(1, 1, 1, 0)
	add_child(_rect)
	_buses()
	_ring = AudioStreamPlayer.new()
	_ring.stream = _ring_tone()
	_ring.bus = "Master"
	_ring.volume_db = -80.0
	add_child(_ring)
	set_process(false)

## cego por bt segundos e surdo por dt segundos (soma com um efeito que ainda esteja passando)
func hit(bt: float, dt: float) -> void:
	if bt > 0.0 and (blind_T - blind_t) < bt:
		blind_T = bt
		blind_t = 0.0
	if dt > 0.0 and (deaf_T - deaf_t) < dt:
		deaf_T = dt
		deaf_t = 0.0
		if not _ring.playing:
			_ring.play()
	set_process(true)
	_process(0.0)

func clear() -> void:
	blind_T = 0.0
	deaf_T = 0.0
	_rect.color.a = 0.0
	if player:
		player.stun = 0.0
	_ring.stop()
	_world(1.0)
	set_process(false)

func _process(dt: float) -> void:
	blind_t += dt
	deaf_t += dt
	# visão: branco total no primeiro terço, depois clareia devagar (a última parte é só um véu leve)
	var a := 0.0
	if blind_T > 0.0 and blind_t < blind_T:
		var u := blind_t / blind_T
		a = 1.0 if u < 0.3 else pow(1.0 - (u - 0.3) / 0.7, 1.6)
	_rect.color = Color(1.0, 1.0, 0.98, a)
	if player:
		player.stun = a
	# audição: surdo (só o zumbido) no primeiro quarto; depois os sons voltam abafados até o normal
	var h := 1.0
	if deaf_T > 0.0 and deaf_t < deaf_T:
		var w := deaf_t / deaf_T
		h = 0.0 if w < 0.25 else pow((w - 0.25) / 0.75, 1.3)
		_ring.volume_db = linear_to_db(maxf(0.0001, 0.85 * (1.0 - h) * (1.0 - h)))
	else:
		_ring.stop()
	_world(h)
	if a <= 0.0 and h >= 1.0:
		clear()

## h: 0 = surdo, 1 = normal
func _world(h: float) -> void:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0 or _lp == null:
		return
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0005, h * h)))
	_lp.cutoff_hz = 250.0 * pow(80.0, h)          # 250 Hz (abafado) .. 20 kHz (normal)
	AudioServer.set_bus_effect_enabled(i, 0, h < 0.99)

func _exit_tree() -> void:
	_world(1.0)
	if get_tree().node_added.is_connected(_route):
		get_tree().node_added.disconnect(_route)
	if player:
		player.stun = 0.0

## monta (uma vez) o barramento "Mundo" -> "Master" com o filtro, e põe nele os sons do jogo
func _buses() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var n := AudioServer.bus_count - 1
		AudioServer.set_bus_name(n, BUS)
		AudioServer.set_bus_send(n, "Master")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(n, lp, 0)
		AudioServer.set_bus_effect_enabled(n, 0, false)
	_lp = AudioServer.get_bus_effect(AudioServer.get_bus_index(BUS), 0) as AudioEffectLowPassFilter
	_route_all(get_tree().root)
	if not get_tree().node_added.is_connected(_route):
		get_tree().node_added.connect(_route)

func _route_all(n: Node) -> void:
	_route(n)
	for c in n.get_children():
		_route_all(c)

func _route(n: Node) -> void:
	if n == _ring:
		return
	if (n is AudioStreamPlayer3D or n is AudioStreamPlayer or n is AudioStreamPlayer2D) and n.bus == &"Master":
		n.bus = BUS

## zumbido agudo contínuo (dois tons próximos dão a leve oscilação do ouvido), 1 s em loop sem emenda
static func _ring_tone() -> AudioStreamWAV:
	if _tone:
		return _tone
	var rate := 22050
	var data := PackedByteArray()
	data.resize(rate * 2)
	for i in rate:
		var t := float(i) / rate
		var v := 0.5 * sin(TAU * 3520.0 * t) + 0.35 * sin(TAU * 3534.0 * t) + 0.08 * sin(TAU * 7040.0 * t)
		data.encode_s16(i * 2, int(clampf(v * 0.7, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = rate
	_tone = w
	return w
