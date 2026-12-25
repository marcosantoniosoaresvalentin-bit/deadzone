## Música do jogo. Fica viva entre as telas (criada pelo Game.init):
##  - loading(): nas telas de carregamento (ao abrir o jogo e antes da partida) toca um trecho só
##    instrumental do tema (8 compassos que se repetem sem emenda);
##  - lobby(espera): quando o lobby aparece, a música do carregamento some, fica um intervalo em silêncio
##    e só então o tema do Deadzone entra devagar; toca a introdução uma vez e depois fica em volta
##    sem emenda no trecho principal (o ponto de volta foi achado batida por batida);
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
const LOBBY_WAIT := 3.0      # segundos entre o lobby aparecer e o tema começar

var _p: Array = []
var _vol := [0.0, 0.0]
var _tgt := [0.0, 0.0]
var _track := ["", ""]
var _cur := 0
var _streams := {}
var _pending := ""          # música que vai começar depois do intervalo
var _wait := 0.0
var _duck := 0.0            # segundos com a música mais baixa (som do emote no saguão)
var _duck_k := 1.0          # quanto da música fica por causa do emote (1 = normal)
var _duck_nivel := 0.4      # quanto da música fica enquanto o emote toca (0,4 = entradas; os gestos pedem menos)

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

## tema do lobby; com espera > 0 a música atual some e o tema só entra depois do intervalo
func lobby(wait := LOBBY_WAIT) -> void:
	if _track[_cur] == "lobby" and (_p[_cur] as AudioStreamPlayer).playing:
		_tgt[_cur] = 1.0
		_pending = ""
		return
	if wait > 0.0:
		stop()
		_pending = "lobby"
		_wait = wait
		return
	play("lobby")

func loading() -> void:
	play("loading")

## emote no saguão/vestuário: a música baixa enquanto o som dele toca e volta devagar
func duck(sec: float, nivel: float = 0.4) -> void:
	_duck_nivel = minf(_duck_nivel, nivel) if _duck > 0.0 else nivel
	_duck = maxf(_duck, sec)

func stop() -> void:
	_tgt = [0.0, 0.0]
	_pending = ""

func play(name: String) -> void:
	_pending = ""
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

func _process_dz(dt: float) -> void:
	if _pending != "":
		_wait -= dt
		if _wait <= 0.0:
			play(_pending)
	var dk := _duck_nivel if _duck > 0.0 else 1.0
	_duck = maxf(0.0, _duck - dt)
	var dmud := _duck_k != dk
	if dmud:
		_duck_k = move_toward(_duck_k, dk, dt * (4.0 if dk < _duck_k else 1.2))
	for i in 2:
		if _vol[i] != _tgt[i] or dmud:
			_vol[i] = move_toward(_vol[i], _tgt[i], dt / (FADE_IN if _tgt[i] > _vol[i] else FADE_OUT))
			(_p[i] as AudioStreamPlayer).volume_db = linear_to_db(maxf(_vol[i] * _duck_k, 0.0001))
			if _tgt[i] == 0.0 and _vol[i] <= 0.0:
				(_p[i] as AudioStreamPlayer).stop()
				_track[i] = ""

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		for p in _p:
			(p as AudioStreamPlayer).stream_paused = what == NOTIFICATION_APPLICATION_PAUSED

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("musica", t0)
