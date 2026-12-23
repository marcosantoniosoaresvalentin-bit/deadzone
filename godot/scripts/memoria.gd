## MEMÓRIA ENTRE AMBIENTES (saguão / treino e partida): cada ambiente fica só com o que é dele. Nó fixo na raiz
## ("Memoria", ligado em Game.init, como a música e a conta).
##  - Chegando no saguão (volta.gd, depois que a partida já saiu da memória): solta o que só a partida usa — sons,
##    ícones e modelos pré-carregados (keep.gd) e os guardados de cada sistema da partida (DA_PARTIDA) — e recolhe os
##    pedidos em segundo plano que ficaram sem dono (quem sai da ilha de espera antes do fim deixava a partida e o mapa
##    grande carregando: eles ficavam presos na memória do saguão e até do treino).
##  - Saindo do saguão: lobby_keep.gd solta as imagens das telas (o que estava sendo lido vem para cá e é solto).
##  O que os dois ambientes usam (personagem, roupas, armas e skins) fica: o Godot só apaga um recurso quando ninguém
##  mais aponta para ele, então soltar a referência guardada nunca tira o que ainda está em uso.
##  - Monitor: cada cena nova ganha uma foto da memória (2 s depois de entrar, quando assenta) em "fotos" (painel de
##    desempenho e testes); nas versões de teste ela também vai para o console.
extends Node

const KEEP := preload("res://scripts/keep.gd")
const PARTIDA := "res://scenes/Match.tscn"
const ILHA := "res://scenes/Espera.tscn"
const ILHA_CENA := "res://assets/ilha/ilha.scn"   # o cenário da ilha (loading.gd pede junto com a cena da ilha)
## guardados dos sistemas da partida (script -> variáveis estáticas): cada sistema refaz o seu quando precisar de novo
const DA_PARTIDA := {
	"res://scripts/gun.gd": ["_imp", "_rem_mesh"],
	"res://scripts/lata_chao.gd": ["all", "_shards_mesh"],
	"res://scripts/money_bag.gd": ["_mats", "_texs", "_res"],
	"res://scripts/deathbox.gd": ["_beam_cy"],          # cilindro da faixa de luz das caixas
	"res://scripts/doors.gd": ["_lasca_q", "_lasca_m"],   # malha e material das lascas das portas
	"res://scripts/chute.gd": ["_mesh", "_tex"],
	"res://scripts/steps.gd": ["_snd", "_last"],
	"res://scripts/shield.gd": ["_snd", "_skins", "_geo_cache", "_intact", "_legs_mesh"],   # + malhas prontas das placas
	"res://scripts/mochila_fis.gd": ["_picks"],
	"res://scripts/chav_fis.gd": ["_malhas"],      # pingentes e correntes (guardados no carregamento da partida)
	"res://scripts/pneus.gd": ["_f_mesh"],
	"res://scripts/bots.gd": ["_fem_low"],
	"res://scripts/veh_parts.gd": ["_wheels"],
	"res://scripts/models.gd": ["_cache"],        # malhas das armas e itens do chão (o saguão monta as dele de novo)
	"res://scripts/drop.gd": ["_hubs"],           # eixos das hélices do avião (seguram as malhas dele)
	"res://scripts/veh_fx.gd": ["_fx_q", "_fx_m", "_burn"],   # partículas das explosões/fogo dos veículos e a lataria queimada
	"res://scripts/fire.gd": ["_sc_mesh", "_sc_mat", "_fl_ramp", "_fl_quad", "_sm_quad", "_sm_ramp"],   # chamas, fumaça e marca de queimado
	"res://scripts/nade.gd": ["_pq", "_pm"],      # partículas das granadas
}
const MAX_FOTOS := 24
const RECOLHE_QUADRO := 6       # pedidos sem dono soltos por quadro (soltar muita coisa de uma vez também engasga)

static var fotos: Array = []    # [{c: cena, t: s, rss, est, vid: MB, obj, res, nos, orf}], a mais nova no fim
static var _pend := {}          # caminho -> true: pedido em segundo plano sem dono (recolher e soltar quando terminar)
static var _sem_rss := false    # o sistema não deixa ler a memória do processo

var _cena := ""
var _cena_p := ""               # caminho da cena do último quadro (o nome só é refeito quando ele muda)
var _foto_em := -1.0
var _t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	_t += dt
	var cs := get_tree().current_scene
	var cp := cs.scene_file_path if cs != null else ""
	if cp != _cena_p:
		_cena_p = cp
		var c := cp.get_file().get_basename()        # ("" vira "", como antes sem cena)
		if c != _cena:
			_cena = c
			_foto_em = _t + 2.0
	if _foto_em >= 0.0 and _t >= _foto_em:
		_foto_em = -1.0
		foto(_cena)
	if not _pend.is_empty():
		_recolhe()

## chegou no saguão: solta o que só a partida usa
static func para_saguao() -> void:
	for p in _da_partida():
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS or st == ResourceLoader.THREAD_LOAD_LOADED:
			_pend[p] = true
	KEEP.soltar()
	DZMap.descartar_prontos()
	for sp in DA_PARTIDA:
		if not ResourceLoader.has_cached(sp):
			continue                 # o sistema nem foi usado
		var s: Script = load(sp)
		for v in DA_PARTIDA[sp]:
			var x = s.get(v)
			if x is Array or x is Dictionary:
				x.clear()
			elif x is Object:
				s.set(v, null)

## a tela de carregamento da partida aproveita o que ainda está sendo lido (não pede de novo, loading.gd pede): esses
## pedidos voltam a ser dela e não são mais soltos aqui
static func parar_partida() -> void:
	if _pend.is_empty():
		return
	for p in _da_partida():
		_pend.erase(p)

## pedido em segundo plano que ninguém vai usar (lobby_keep.gd saindo do saguão)
static func descartar(p: String) -> void:
	_pend[p] = true

## tudo o que a tela de carregamento da partida pede em segundo plano
static func _da_partida() -> PackedStringArray:
	var out := KEEP.paths().duplicate()
	for p in DZMap.tile_paths():
		out.append(String(p))
	out.append(PARTIDA)
	out.append(ILHA)
	out.append(ILHA_CENA)
	return out

func _recolhe() -> void:
	var n := 0
	for p in _pend.keys():
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(p)       # recolhe e solta (ninguém guarda)
			n += 1
		_pend.erase(p)
		if n >= RECOLHE_QUADRO:
			break

## memória do processo (MB, como o sistema conta); -1 se o sistema não informar (depois da primeira falha nem tenta)
static func rss_mb() -> float:
	if _sem_rss:
		return -1.0
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		_sem_rss = true
		return -1.0
	for i in 80:                 # o arquivo tem umas 50 linhas: contado, para a leitura nunca ficar presa
		if f.eof_reached():
			break
		var l := f.get_line()
		if l.begins_with("VmRSS:"):
			return float(l.substr(6).strip_edges().split(" ")[0]) / 1024.0
	return -1.0

static func foto(cena: String) -> Dictionary:
	var d := {"c": cena, "t": Time.get_ticks_msec() / 1000.0, "rss": rss_mb(),
		"est": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"vid": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"obj": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"res": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"nos": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orf": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"pend": _pend.size()}
	fotos.append(d)
	while fotos.size() > MAX_FOTOS:
		fotos.pop_front()
	if OS.is_debug_build():
		print("MEMORIA %s: processo %.0f MB | godot %.0f MB | video %.0f MB | objetos %d | recursos %d | nos %d | orfaos %d | sem dono %d" % [
			cena, d.rss, d.est, d.vid, d.obj, d.res, d.nos, d.orf, d.pend])
	return d
