## Música do jogo. Fica viva entre as telas (criada pelo Game.init):
##  - lobby(): o tema do Deadzone entra devagar; toca a introdução uma vez e depois fica em volta
##    sem emenda no trecho principal (o ponto de volta foi achado batida por batida);
##  - stop(): some devagar (ao entrar na partida);
##  - pausa quando o jogo vai para segundo plano;
##  - volume próprio: Configurações > Música (barramento de áudio "Musica").
extends Node

const LOBBY := "res://assets/music/lobby.ogg"
const LOOP_FROM := 6.064      # segundos: depois da introdução, a música volta para cá
const FADE_IN := 1.6
const FADE_OUT := 1.2

var player: AudioStreamPlayer
var _target := 0.0
var _cur := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("Musica") < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Musica")
		AudioServer.set_bus_send(i, "Master")
	player = AudioStreamPlayer.new()
	player.bus = "Musica"
	player.volume_db = -80.0
	add_child(player)
	apply_volume()

## volume das configurações (0 a 100)
func apply_volume() -> void:
	var v := clampf(float(Game.settings.get("music", 70)) / 100.0, 0.0, 1.0)
	var i := AudioServer.get_bus_index("Musica")
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)

func lobby() -> void:
	if player.stream == null:
		var s: AudioStreamOggVorbis = load(LOBBY)
		if s == null:
			return
		s.loop = true
		s.loop_offset = LOOP_FROM
		player.stream = s
	_target = 1.0
	if not player.playing:
		_cur = 0.0
		player.volume_db = -80.0
		player.play()

func stop() -> void:
	_target = 0.0

func _process(dt: float) -> void:
	if _cur != _target:
		_cur = move_toward(_cur, _target, dt / (FADE_IN if _target > _cur else FADE_OUT))
		player.volume_db = linear_to_db(maxf(_cur, 0.0001))
		if _target == 0.0 and _cur <= 0.0:
			player.stop()

func _notification(what: int) -> void:
	if player == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		player.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		player.stream_paused = false
