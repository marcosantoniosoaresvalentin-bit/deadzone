## SETORES DO MAPA (filho do mapa, scripts/map.gd). O mapa de 4 × 4 km vem em 146 blocos de 256 m (res://map/tiles).
## Ficam sempre: terreno, casca dos prédios, paredes de dentro, interiores e colisões (vistos de longe ou precisam
## bater). Saem da memória longe da câmera e voltam antes de ela chegar perto:
##  - detalhes dos prédios (predios_det_*: molduras, grades, beiradas; ~68 MB no mapa inteiro);
##  - malhas só de sombra (sombra_*; ~44 MB). Na Baixa, que não tem sombra, nunca ficam.
## Voltar = pedir o arquivo do bloco de novo em segundo plano. No modo REUSE o Godot não lê de novo o que ainda está
## vivo (terreno, casca, colisões): só as malhas que tinham saído. Daí remonta só aqueles nós. As malhas de uma camada
## que está fora ganham um marcador no cache com o mesmo caminho: assim o arquivo pedido para os detalhes não traz
## junto as sombras (e vice-versa).
## Orçamento: um arquivo lido por vez, um bloco montado por quadro, poucos desmontados por quadro, sempre os mais
## perto primeiro. O ponto usado é a câmera e também onde ela vai estar daqui a SETOR_ANTECIPA s: andando, dirigindo
## ou caindo de paraquedas, o setor para onde o jogador vai fica pronto antes.
## Os números ficam em scripts/distancias.gd (SETOR_*, PREDIO_DETALHE, PREDIO_SOMBRA).
extends Node

const D = preload("res://scripts/distancias.gd")
## camada -> começo do nome dos nós dela nos blocos
const CAMADAS := {"det": "predios_det", "som": "sombra_"}

## blocos que têm alguma camada: {i: posição aqui, p: arquivo, no: Node3D, caixa: {camada: AABB}, nos: {camada: [MeshInstance3D]},
## malhas: {camada: [caminho]}, marc: {camada: [Resource]}, erro: bool, ids: índices das camadas no arquivo (_indices)}
var _b: Array = []
var _lendo := -1              # bloco cujo arquivo está sendo lido
var _lendo_quer: Array = []   # camadas pedidas nessa leitura
var _lendo_us := 0
var _t := 0.0
var _espera := 1.0            # começa depois que a câmera está no lugar
var _cam := Vector3.INF
var _vel := Vector3.ZERO
var _entra: Array = []        # [distância, bloco, camadas], mais perto primeiro
var _sai: Array = []          # [distância, bloco, camada], o mais longe no fim
var _mats: Array = []         # materiais internos das camadas: ficam vivos (não recompila shader nem relê)
# números para teste e para o painel de desempenho
var montados := 0
var soltos := 0
var leitura_max_ms := 0.0

func _ready() -> void:
	add_to_group("dz_dist")

## map.gd chama para cada bloco já colocado no mapa
func registra(t: Node3D, caminho: String) -> void:
	var b := {"i": _b.size(), "p": caminho, "no": t, "caixa": {}, "nos": {}, "malhas": {}, "marc": {}, "erro": false,
		"ids": PackedInt32Array()}
	var vistos := {}
	for c in t.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var k := _camada(String(mi.name))
		if k == "":
			continue
		var a: AABB = mi.global_transform * mi.get_aabb()
		if b.caixa.has(k):
			a = (b.caixa[k] as AABB).merge(a)
		else:
			b.nos[k] = []
			b.malhas[k] = []
			b.marc[k] = []
		b.caixa[k] = a
		b.nos[k].append(mi)
		b.malhas[k].append(mi.mesh.resource_path)
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m and m.resource_path.contains("::") and not vistos.has(m):
				vistos[m] = true
				_mats.append(m)
		_faixa(mi, k)
	if not b.caixa.is_empty():
		_b.append(b)

static func _camada(nm: String) -> String:
	for k in CAMADAS:
		if nm.begins_with(CAMADAS[k]):
			return k
	return ""

## até onde a camada aparece (m); 0 = nunca (sombra na Baixa)
static func alcance(k: String) -> float:
	if k == "det":
		return D.por_q(D.PREDIO_DETALHE) * D.auto("det")
	return D.por_q(D.PREDIO_SOMBRA)

func _faixa(mi: MeshInstance3D, k: String) -> void:
	var a := alcance(k)
	mi.visibility_range_end = D.fim_godot(a, D.PREDIO_MARGEM) if a > 0.0 else 0.001
	mi.visibility_range_end_margin = D.PREDIO_MARGEM if a > 0.0 else 0.0
	if k == "det":
		mi.lod_bias = D.por_q(D.PREDIO_LOD_BIAS)

## qualidade ou degrau automático mudou (grupo dz_dist): faixas novas e conta de novo já
func aplicar_dist() -> void:
	for b in _b:
		for k in b.nos:
			for mi in b.nos[k]:
				if is_instance_valid(mi):
					_faixa(mi, k)
	_t = 0.0

func _process(dt: float) -> void:
	if _b.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _espera > 0.0:
		_espera -= dt
		return
	_le()
	_t -= dt
	if _t <= 0.0:
		_t = D.SETOR_CONTA
		_conta(cam.global_position)
	var n := D.SETOR_SAI_POR_QUADRO
	while n > 0 and not _sai.is_empty():
		var s: Array = _sai.pop_back()
		var b: Dictionary = s[1]
		if not b.nos[s[2]].is_empty() and b.i != _lendo:
			_solta(b, s[2])
			n -= 1
	while _lendo < 0 and not _entra.is_empty():
		var e: Array = _entra.pop_front()
		var eb: Dictionary = e[1]
		var quer: Array = (e[2] as Array).filter(func(k): return eb.nos[k].is_empty())
		if not quer.is_empty() and not eb.erro:
			_pede(eb, quer)

static func _dist(a: AABB, p: Vector3) -> float:
	return p.distance_to(p.clamp(a.position, a.end))

## o que cada bloco precisa agora (a câmera e onde ela vai estar)
func _conta(c: Vector3) -> void:
	if _cam != Vector3.INF:
		var v := (c - _cam) / D.SETOR_CONTA
		_vel = Vector3.ZERO if v.length() > 150.0 else _vel.lerp(v, 0.6)    # pulo de câmera (espectador) não conta
	_cam = c
	var f := c + _vel * D.SETOR_ANTECIPA
	_entra.clear()
	_sai.clear()
	# alcance de cada camada: só depende da qualidade e do degrau, igual para todos os blocos nesta conta
	var alc_k := {}
	for k in CAMADAS:
		alc_k[k] = alcance(k)
	for i in _b.size():
		var b: Dictionary = _b[i]
		if b.erro or i == _lendo:
			continue
		var quer := []
		var perto := INF
		for k in b.caixa:
			var alc: float = alc_k[k]
			var a: AABB = b.caixa[k]
			var d := minf(_dist(a, c), _dist(a, f))
			if not b.nos[k].is_empty():
				if alc <= 0.0 or d > alc + D.SETOR_PREPARA + D.SETOR_MARGEM:
					_sai.append([d, b, k])
			elif alc > 0.0 and d < alc + D.SETOR_PREPARA:
				quer.append(k)
				perto = minf(perto, d)
		if not quer.is_empty():
			_entra.append([perto, b, quer])
	_entra.sort_custom(func(x, y): return x[0] < y[0])
	_sai.sort_custom(func(x, y): return x[0] < y[0])

## pede o arquivo do bloco em segundo plano; as camadas pedidas perdem o marcador para virem de verdade
func _pede(b: Dictionary, quer: Array) -> void:
	for k in quer:
		b.marc[k].clear()
	var err := ResourceLoader.load_threaded_request(b.p, "", false, ResourceLoader.CACHE_MODE_REUSE)
	if err != OK:
		b.erro = true
		push_warning("setores: não pediu %s (%d)" % [b.p, err])
		return
	_lendo = b.i
	_lendo_quer = quer
	_lendo_us = Time.get_ticks_usec()

## o arquivo pedido chegou: monta as camadas que ainda fazem falta
func _le() -> void:
	if _lendo < 0:
		return
	var b: Dictionary = _b[_lendo]
	var st := ResourceLoader.load_threaded_get_status(b.p)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	_lendo = -1
	leitura_max_ms = maxf(leitura_max_ms, (Time.get_ticks_usec() - _lendo_us) / 1000.0)
	var ps: PackedScene = ResourceLoader.load_threaded_get(b.p) if st == ResourceLoader.THREAD_LOAD_LOADED else null
	if ps == null:
		b.erro = true
		push_warning("setores: não leu " + b.p)
		return
	var monta := []
	for k in _lendo_quer:
		var alc := alcance(k)
		if b.nos[k].is_empty() and alc > 0.0 and \
				minf(_dist(b.caixa[k], _cam), _dist(b.caixa[k], _cam + _vel * D.SETOR_ANTECIPA)) <= alc + D.SETOR_PREPARA + D.SETOR_MARGEM:
			monta.append(k)
	if not monta.is_empty():
		_monta(b, ps.get_state(), monta)
	ps = null
	# o que veio no arquivo e não foi montado acabou de sair da memória: marcador de novo
	for k in b.caixa:
		if b.nos[k].is_empty():
			_marca(b, k)

func _monta(b: Dictionary, st: SceneState, monta: Array) -> void:
	var t := b.no as Node3D
	if not is_instance_valid(t):
		return
	for i in _indices(b, st):
		var nm := String(st.get_node_name(i))
		var k := _camada(nm)
		if k == "" or not monta.has(k) or t.has_node(NodePath(nm)):
			continue
		var props := {}
		for j in st.get_node_property_count(i):
			props[st.get_node_property_name(i, j)] = st.get_node_property_value(i, j)
		if not (props.get(&"mesh") is Mesh):
			continue
		var mi := MeshInstance3D.new()
		for pn in props:
			mi.set(pn, props[pn])
		mi.name = nm
		for g in st.get_node_groups(i):
			mi.add_to_group(g, true)
		_faixa(mi, k)
		t.add_child(mi)
		b.nos[k].append(mi)
	montados += 1

## nós das camadas no arquivo do bloco (MeshInstance3D filhos diretos com nome de camada), em ordem. O arquivo do bloco
## não muda na partida: a 1ª montagem guarda os índices e as outras só conferem (algo diferente: varre de novo)
func _indices(b: Dictionary, st: SceneState) -> PackedInt32Array:
	var n := st.get_node_count()
	var ids: PackedInt32Array = b.get("ids", PackedInt32Array())
	var ok := not ids.is_empty()
	for i in ids:
		if i >= n or st.get_node_type(i) != &"MeshInstance3D" or _camada(String(st.get_node_name(i))) == "" \
				or String(st.get_node_path(i, true)) != ".":
			ok = false
			break
	if ok:
		return ids
	ids = PackedInt32Array()
	for i in n:
		# o tipo primeiro: os milhares de CollisionShape3D saem aqui, sem montar o caminho do pai
		if st.get_node_type(i) != &"MeshInstance3D" or _camada(String(st.get_node_name(i))) == "" \
				or String(st.get_node_path(i, true)) != ".":
			continue
		ids.append(i)
	b["ids"] = ids
	return ids

func _solta(b: Dictionary, k: String) -> void:
	for mi in b.nos[k]:
		if is_instance_valid(mi):
			mi.free()
	b.nos[k].clear()
	_marca(b, k)
	soltos += 1

## marcador no cache no lugar de cada malha que saiu (o arquivo do bloco pedido por outra camada não lê esta)
func _marca(b: Dictionary, k: String) -> void:
	if not b.marc[k].is_empty():
		return
	for p in b.malhas[k]:
		if not ResourceLoader.has_cached(p):
			var r := Resource.new()
			r.take_over_path(p)
			b.marc[k].append(r)

## (teste/painel) camadas na memória agora: {det: [vivos, total], som: [vivos, total]}
func vivos() -> Dictionary:
	var out := {}
	for b in _b:
		for k in b.caixa:
			var v: Array = out.get(k, [0, 0])
			v[0] += 0 if b.nos[k].is_empty() else 1
			v[1] += 1
			out[k] = v
	return out
