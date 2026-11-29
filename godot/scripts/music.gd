## Música do jogo. Fica viva entre as telas (criada pelo Game.init):
##  - lobby(): o tema do Deadzone entra devagar; toca a introdução uma vez e depois fica em volta
##    sem emenda no trecho principal (o ponto de volta foi achado batida por batida);
##  - loading(): na tela de carregamento da partida, passa suavemente para um trecho só instrumental
##    do tema (8 compassos que se repetem sem emenda);
##  - stop(): some devagar (quando a partida começa);
##  - pausa quando o jogo vai para segundo plano;
##  - volume próprio: Configurações > Música (barramento de áudio "Musica").
## Dois tocadores: um entra enquanto o outro sai (troca de música sem corte).
extends Node

const TRACKS := {
	"lobby": {"path": "res://assets/music/lobby.ogg", "from": 6.064},
	"loading": {"path": "res://assets/music/loading.ogg", "from": 0.0},
}
const FADE_IN := 1.6
const FADE_OUT := 1.2

var _p: Array = []
var _vol := [0.0, 0.0]
var _tgt := [0.0, 0.0]
var _track := ["", ""]
var _cur := 0
var _streams := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("Musica") < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Musica")
		AudioServer.set_bus_send(i, "Master")
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Musica"
		p.volume_db = -80.0
		add_child(p)
		_p.append(p)
	apply_volume()

## volume das configurações (0 a 100)
func apply_volume() -> void:
	var v := clampf(float(Game.settings.get("music", 70)) / 100.0, 0.0, 1.0)
	var i := AudioServer.get_bus_index("Musica")
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)

func lobby() -> void:
	play("lobby")

func loading() -> void:
	play("loading")

func stop() -> void:
	_tgt = [0.0, 0.0]

func play(name: String) -> void:
	if _p.is_empty() or not TRACKS.has(name):
		return
	if _track[_cur] == name and (_p[_cur] as AudioStreamPlayer).playing:
		_tgt[_cur] = 1.0
		return
	if not _streams.has(name):
		var s: AudioStreamOggVorbis = load(TRACKS[name].path)
		if s == null:
			return
		s.loop = true
		s.loop_offset = TRACKS[name].from
		_streams[name] = s
	_tgt[_cur] = 0.0                      # a música atual sai devagar...
	var nxt := 1 - _cur                   # ...enquanto a nova entra no outro tocador
	var p: AudioStreamPlayer = _p[nxt]
	p.stream = _streams[name]
	p.volume_db = -80.0
	_vol[nxt] = 0.0
	_tgt[nxt] = 1.0
	_track[nxt] = name
	p.play()
	_cur = nxt

func _process(dt: float) -> void:
	for i in 2:
		if _vol[i] != _tgt[i]:
			_vol[i] = move_toward(_vol[i], _tgt[i], dt / (FADE_IN if _tgt[i] > _vol[i] else FADE_OUT))
			(_p[i] as AudioStreamPlayer).volume_db = linear_to_db(maxf(_vol[i], 0.0001))
			if _tgt[i] == 0.0 and _vol[i] <= 0.0:
				(_p[i] as AudioStreamPlayer).stop()
				_track[i] = ""

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		for p in _p:
			(p as AudioStreamPlayer).stream_paused = what == NOTIFICATION_APPLICATION_PAUSED
