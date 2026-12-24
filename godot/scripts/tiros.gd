## MARCAS DE TIRO e ECO DE LONGE: tiro de inimigo (bot ou jogador de outra equipe) aparece por um instante no minimapa,
## no mapa grande (minimap.gd) e na bússola do topo (hud_combat.gd), na direção de onde veio; e tiro sem silenciador se
## ouve de longe pelo eco (som grave e abafado, com a reverberação dos morros, chegando um pouco depois do tiro).
##  - sem silenciador: marca e eco de longe. Alcance pela arma: pistola 220 m, submetralhadora e escopeta 300 m, fuzil
##    500 m, sniper 800 m. Até 100 m a marca fica em cima de quem atirou; mais longe ela cai perto, não em cima (até 7%
##    da distância para o lado, sorteado uma vez por atirador: os tiros seguidos dele não ficam pulando)
##  - com silenciador: sem eco e só marca bem perto (30 a 60 m), em cinza; o som direto fica baixo e abafado para todo
##    mundo (gun.gd: barramento "Silenciado")
##  - tiro da minha equipe não marca (os parceiros já estão no mapa), mas o eco se ouve igual; o meu tiro não marca
##    para mim
## Quem chama: gun.gd remote_shot_sound (tiros dos bots e dos jogadores da rede, com o silenciador no aviso do tiro)
extends Node3D

const DZItems = preload("res://scripts/items.gd")
const ALCANCE := {"pistol": 220.0, "smg": 300.0, "shotgun": 300.0, "rifle": 500.0, "sniper": 800.0}
const ALCANCE_SIL := {"pistol": 30.0, "smg": 35.0, "shotgun": 35.0, "rifle": 45.0, "sniper": 60.0}
const MAX := 820.0          # m: além disso ninguém ouve nada (bots.gd nem chama o som de mais longe)
const VIDA := 3.0           # s que a marca fica depois do último tiro (vai sumindo no último SOME)
const VIDA_SIL := 1.8
const SOME := 1.0
const PULSO := 0.55         # s do anel que abre quando a marca aparece (ou quando o atirador volta a atirar)
const PULSO_DE_NOVO := 0.9  # s sem atirar para o anel abrir de novo (rajada não fica piscando)
const EXATO := 100.0        # m: até aqui a marca fica em cima de quem atirou
const ERRO := 0.07          # além: até 7% da distância para o lado
const MARCAS_MAX := 24
const ECO_DE := 70.0        # m: o eco começa a entrar (baixinho, junto com o som direto que vai sumindo)
const ECO_CHEIO := 150.0    # m: eco no mais forte; daí até o fim do alcance ele vai ficando mais fraco
const ECO_DB := [-30.0, -18.0, -20.0]   # dB do eco em ECO_DE, em ECO_CHEIO e no fim do alcance (medido: o tiro de
                                        # 150 m não fica mais alto que o de 100 m e o do fim ainda fica acima do vento e do mar)
const ECO_VOZES := 6
const COR := Color(1.0, 0.3, 0.12)          # marca de tiro: vermelho alaranjado
const COR_SIL := Color(0.6, 0.66, 0.74)     # tiro com silenciador (bem perto): cinza
const BUS_ECO := &"Eco"
const BUS_SIL := &"Silenciado"

## marcas vivas: {k (quem atirou), p (lugar no mapa, com o erro), d (distância), sil, vida, t (relógio do último
## tiro), pulso (relógio em que o anel abriu), err (Vector2: lado e tamanho do erro); "a" (0..1, some no fim) e "pu"
## (0..1 do anel abrindo, -1 sem anel) são postos a cada quadro por marcas()
var lista: Array = []
var _t := 0.0               # relógio da partida (s, soma dos quadros): marcas e ecos andam com o jogo
var _eco: Array = []        # tocadores do eco (fixos, reaproveitados)
var _eco_i := 0
var _fila: Array = []       # ecos esperando a hora de tocar: [hora no relógio, lugar, som, volume, tom]
var _sons := {}
var _mf := -1
var _mc: Array = []

## alcance em que o tiro dessa arma ainda é notado (m)
static func alcance(wid: String, sil: bool) -> float:
	var W: Dictionary = DZItems.WEAPONS.get(wid, {})
	var kind := String(W.get("kind", "rifle"))
	return float((ALCANCE_SIL if sil else ALCANCE).get(kind, 45.0 if sil else 500.0))

## ouvi um tiro: marca (inimigo, dentro do alcance) e eco (sem silenciador, de longe). ouvido = onde a câmera está
func ouvir(quem: String, at: Vector3, wid: String, sil: bool, inimigo: bool, ouvido: Vector3) -> void:
	if not at.is_finite():
		return
	var r := alcance(wid, sil)
	var d := ouvido.distance_to(at)
	if d > r:
		return
	if not sil and d >= ECO_DE:
		_eco_poe(at, wid, d, r)
	if not inimigo:
		return
	var k := quem if quem != "" else "%d,%d" % [int(at.x / 10.0), int(at.z / 10.0)]
	var now := _t
	var m: Dictionary = {}
	for e in lista:
		if String(e.k) == k:
			m = e
			break
	if m.is_empty():
		var ang := randf() * TAU
		m = {"k": k, "err": Vector2(cos(ang), sin(ang)) * randf_range(0.45, 1.0), "pulso": now}
		lista.append(m)
		if lista.size() > MARCAS_MAX:
			lista.remove_at(0)
	elif now - float(m.t) > PULSO_DE_NOVO:
		m["pulso"] = now
	var p := at
	if d > EXATO:
		var off: Vector2 = (m.err as Vector2) * (d * ERRO)
		p += Vector3(off.x, 0.0, off.y)
	m["p"] = p
	m["d"] = d
	m["sil"] = sil
	m["vida"] = VIDA_SIL if sil else VIDA
	m["t"] = now
	_mf = -1                                   # aparece já (marcas() refaz a lista)

## marcas vivas neste quadro, cada uma com "a" (força, some no fim) e "pu" (anel abrindo 0..1, -1 sem anel)
func marcas() -> Array:
	var f := Engine.get_process_frames()
	if f == _mf:
		return _mc
	_mf = f
	var out: Array = []
	var i := lista.size() - 1
	while i >= 0:
		var m: Dictionary = lista[i]
		var idade := _t - float(m.t)
		var vida := float(m.vida)
		if idade >= vida:
			lista.remove_at(i)
		else:
			m["a"] = clampf((vida - idade) / SOME, 0.0, 1.0)
			var pu := _t - float(m.pulso)
			m["pu"] = pu / PULSO if pu < PULSO else -1.0
			out.append(m)
		i -= 1
	_mc = out
	return out

## ícone da marca: disco escuro, disco colorido e o clarão (estrela de 8 pontas) branco no meio
static func icone(ci: CanvasItem, at: Vector2, s: float, m: Dictionary) -> void:
	var a := float(m.get("a", 1.0))
	var cor: Color = COR_SIL if bool(m.get("sil", false)) else COR
	ci.draw_circle(at, s + 1.8, Color(0, 0, 0, 0.6 * a))
	ci.draw_circle(at, s, Color(cor, a))
	var pts := PackedVector2Array()
	for j in 16:
		var ang := float(j) * TAU / 16.0 - PI * 0.5
		var rr := s * (0.78 if j % 2 == 0 else 0.3)
		pts.append(at + Vector2(cos(ang), sin(ang)) * rr)
	ci.draw_colored_polygon(pts, Color(1, 1, 1, 0.95 * a))

## anel que abre em volta da marca quando ela aparece (raio de s até s_max)
static func anel(ci: CanvasItem, at: Vector2, s: float, s_max: float, m: Dictionary) -> void:
	var pu := float(m.get("pu", -1.0))
	if pu < 0.0:
		return
	var cor: Color = COR_SIL if bool(m.get("sil", false)) else COR
	ci.draw_arc(at, lerpf(s, s_max, pu), 0.0, TAU, 32, Color(cor, (1.0 - pu) * 0.9), 2.5, true)

# ---------------- eco de longe ----------------
## o eco sai do barramento "Eco" (filtro que tira o estalo e reverberação com o retorno dos morros); o volume vem da
## distância: entra baixinho enquanto o som direto some (70 a 150 m), depois vai enfraquecendo até o fim do alcance; e
## o som chega um pouco depois do tiro
static func eco_db(d: float, r: float) -> float:
	if d < ECO_CHEIO:
		return lerpf(float(ECO_DB[0]), float(ECO_DB[1]), clampf((d - ECO_DE) / (ECO_CHEIO - ECO_DE), 0.0, 1.0))
	return lerpf(float(ECO_DB[1]), float(ECO_DB[2]), clampf((d - ECO_CHEIO) / maxf(1.0, r - ECO_CHEIO), 0.0, 1.0))

func _eco_poe(at: Vector3, wid: String, d: float, r: float) -> void:
	var W: Dictionary = DZItems.WEAPONS.get(wid, {})
	var st := _som(String(W.get("snd", "ar")))
	if st == null:
		return
	var vol := eco_db(d, r)
	bus_eco()                                  # cria/religa o barramento (o "Mundo" pode ter nascido depois)
	var tom := float(W.get("pitch", 1.0)) * randf_range(0.83, 0.9)        # de longe soa mais grave
	var atraso := clampf(d / 343.0 * 0.4, 0.06, 0.75)                     # só um pouco: não descola do tiro
	_fila.append([_t + atraso, at, st, vol, tom])

func _process(dt: float) -> void:
	_t += dt
	if _fila.is_empty():
		return
	var i := 0
	while i < _fila.size():
		var q: Array = _fila[i]
		if _t >= float(q[0]):
			_eco_toca(q[1], q[2], q[3], q[4])
			_fila.remove_at(i)
		else:
			i += 1

func _eco_toca(at: Vector3, st: AudioStream, vol: float, tom: float) -> void:
	if _eco.is_empty() or not is_instance_valid(_eco[0]):
		_eco.clear()
		var bus := bus_eco()
		for k in ECO_VOZES:
			var a := AudioStreamPlayer3D.new()
			a.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED   # o volume já vem da distância
			a.max_distance = 0.0
			a.panning_strength = 0.85
			a.bus = bus
			add_child(a)
			_eco.append(a)
	# um tocador livre; todos tocando: o que já está mais no fim
	var esc: AudioStreamPlayer3D = null
	var mais := -1.0
	for k in ECO_VOZES:
		var a: AudioStreamPlayer3D = _eco[(_eco_i + k) % ECO_VOZES]
		if not a.playing:
			esc = a
			_eco_i = (_eco_i + k + 1) % ECO_VOZES
			break
		var pp := a.get_playback_position()
		if pp > mais:
			mais = pp
			esc = a
	if esc == null:
		return
	esc.stream = st
	esc.volume_db = vol
	esc.pitch_scale = tom
	esc.global_position = at
	esc.play()

func _som(nome: String) -> AudioStream:
	if not _sons.has(nome):
		var cam := "res://assets/sfx/armas/%s.ogg" % nome
		_sons[nome] = load(cam) if ResourceLoader.exists(cam) else null
	return _sons[nome]

# ---------------- barramentos ----------------
## "Eco": tira o estalo (só o grave chega de longe) e reverbera, com um retorno atrasado (o eco dos morros)
static func bus_eco() -> StringName:
	if AudioServer.get_bus_index(BUS_ECO) < 0:
		AudioServer.add_bus()
		var n := AudioServer.bus_count - 1
		AudioServer.set_bus_name(n, BUS_ECO)
		AudioServer.set_bus_send(n, &"Master")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 1200.0
		lp.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(n, lp, 0)
		var rv := AudioEffectReverb.new()
		rv.predelay_msec = 170.0
		rv.predelay_feedback = 0.42
		rv.room_size = 0.9
		rv.damping = 0.55
		rv.spread = 1.0
		rv.hipass = 0.06
		rv.dry = 0.55
		rv.wet = 0.62
		AudioServer.add_bus_effect(n, rv, 1)
	_liga(BUS_ECO)
	return BUS_ECO

## "Silenciado": tiro com silenciador sem o estrondo grave e sem o estalo agudo (fica o "tuc" abafado)
static func bus_sil() -> StringName:
	if AudioServer.get_bus_index(BUS_SIL) < 0:
		AudioServer.add_bus()
		var n := AudioServer.bus_count - 1
		AudioServer.set_bus_name(n, BUS_SIL)
		AudioServer.set_bus_send(n, &"Master")
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 320.0
		AudioServer.add_bus_effect(n, hp, 0)
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 3400.0
		AudioServer.add_bus_effect(n, lp, 1)
	_liga(BUS_SIL)
	return BUS_SIL

## o barramento normal dos sons do jogo ("Mundo" depois da granada atordoante, flash_fx.gd; senão "Master")
static func bus_base() -> StringName:
	return &"Mundo" if AudioServer.get_bus_index(&"Mundo") >= 0 else &"Master"

## "Eco" e "Silenciado" mandam para o "Mundo" quando ele existe (a granada atordoante abafa eles também). Um barramento
## só manda para outro que vem antes dele na lista: o "Mundo" nasce depois (na 1ª granada), então eles vão para o fim
static func _liga(nome: StringName) -> void:
	var mi := AudioServer.get_bus_index(&"Mundo")
	if mi < 0:
		return
	var n := AudioServer.get_bus_index(nome)
	if n < 0:
		return
	if n < mi:
		AudioServer.move_bus(n, AudioServer.bus_count)
		n = AudioServer.get_bus_index(nome)
	if AudioServer.get_bus_send(n) != &"Mundo":
		AudioServer.set_bus_send(n, &"Mundo")
