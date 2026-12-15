## AQUECER OS SHADERS NA TELA DE CARREGAMENTO (filho do main.gd; some quando acaba).
## O celular monta cada shader na primeira vez que ele é desenhado DE UM JEITO, e o mesmo material vira outro programa
## perto de uma luz (clarão do tiro, explosão, fogo), numa multimesh (árvores, partículas) ou na sombra do sol. Montar
## leva dezenas de ms no Mali, e isso acontecia no meio da partida: o primeiro tiro perto de cada coisa, a primeira
## granada, o primeiro pouso perto dos prédios...
## Aqui, ainda atrás da capa de carregamento, cada material da partida (os da cena, os das camadas que os setores
## carregam depois e o paraquedas) é desenhado minúsculo na frente da câmera, do jeito que é usado (malha comum ou
## multimesh). Na Média e na Alta duas vezes, uma com uma luz pontual em cima e outra sem; na Baixa uma vez só (lá os
## efeitos não acendem luz: distancias.gd luz_efeito). Vai em lotes (cada desenho fica 2 quadros na tela) e o lote
## cresce quando o quadro sai rápido. O Godot guarda o que montou no cache dele (user://shader_cache): da segunda
## partida em diante quase tudo sai pronto e isto leva poucos quadros. Com a capa por mais de LIMITE_S (só na primeira
## partida depois de instalar), a capa sai e o resto continua no avião, um desenho por quadro.
extends Node

const DZModels = preload("res://scripts/models.gd")
const DIST = preload("res://scripts/distancias.gd")
const TAM := 0.0004            # tamanho dos pedacinhos
const LIMITE_S := 9.0          # tempo máximo com a capa
const LOTE_MAX := 96

var main: Node
var fila: Array = []           # [material, instanciado, faz sombra]
var _i := 0                    # próximo desenho (cada material vira _por desenhos)
var _por := 2                  # 2: sem luz e com a luz pontual; 1 na Baixa (sem luz de efeito)
var _lote := 8
var _vivos: Array = []         # [quadro em que sai, nó]
var _quadro := 0
var _us := 0
var _t := 0.0
var _capa := true
var _base: Node3D
var _com: Node3D               # pedacinhos com a luz pontual em cima
var _sem: Node3D               # pedacinhos sem luz
var _quad: QuadMesh
var _mm: MultiMesh
var _sombra := false
var acabou := false
var desenhados := 0            # teste: quantos pedacinhos foram para a tela
var ms_total := 0.0            # teste: tempo com a capa
static var ultimo := {}        # teste e painel: como foi o último aquecimento

## começa (fim da montagem da partida, com a capa ainda na tela)
func comecar(m: Node) -> void:
	main = m
	var t0 := Time.get_ticks_usec()
	# o paraquedas e o saco de moedas só são criados na hora (alguém abre o paraquedas, alguém deixa cair dinheiro): um
	# de cada é montado aqui atrás da capa, o modelo é lido agora e os materiais (guardados por eles) entram na fila
	var temp: Array = []
	for sc in ["res://scripts/chute.gd", "res://scripts/money_bag.gd"]:
		var n: Node3D = load(sc).new()
		n.name = "Aquecer_" + sc.get_file().get_basename()
		add_child(n)
		temp.append(n)
	fila = coletar([main], _extras())
	for n in temp:
		n.queue_free()
	var sun = main.get("sun")
	_sombra = sun != null and (sun as DirectionalLight3D).shadow_enabled
	_por = 2 if DIST.luz_efeito() else 1
	_quad = QuadMesh.new()
	_quad.size = Vector2.ONE * TAM
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = _quad
	_mm.instance_count = 1
	_mm.set_instance_transform(0, Transform3D.IDENTITY)
	_base = Node3D.new()
	_base.name = "AquecerShaders"
	_com = Node3D.new()
	_com.position = Vector3(-0.25, 0.0, 0.0)
	_base.add_child(_com)
	if _por == 2:
		var luz := OmniLight3D.new()
		luz.omni_range = 0.18
		luz.light_energy = 1.0
		luz.shadow_enabled = false
		luz.position = Vector3(0.0, 0.0, 0.05)
		_com.add_child(luz)
	_sem = Node3D.new()
	_sem.position = Vector3(0.25, 0.0, 0.0)
	_base.add_child(_sem)
	ms_total = (Time.get_ticks_usec() - t0) / 1000.0
	if fila.is_empty():
		_fim()

## o que ainda não está na cena: as camadas que os setores do mapa tiram e põem (detalhes dos prédios, malhas de
## sombra), os modelos do loot e de todas as armas (cada arma tem shader próprio), o impacto da bala e o feixe da
## caixa de quem morreu. Cada um: material ou [material, multimesh]
func _extras() -> Array:
	var out: Array = []
	var w = main.get("world")
	if w != null and is_instance_valid(w):
		for c in (w as Node).get_children():
			var ms = c.get("_mats")
			if ms is Array:
				out.append_array(ms)
				break
	var lt = main.get("loot")
	if lt != null and is_instance_valid(lt) and lt.has_method("chaves_modelos"):
		for k in lt.chaves_modelos():
			var me: Mesh = DZModels.item(String(k))
			if me:
				for i in me.get_surface_count():
					out.append(me.surface_get_material(i))
	out.append_array(load("res://scripts/gun.gd").aquecer_mats())
	out.append(load("res://scripts/deathbox.gd")._beam_mat())
	# tábuas da porta quebrada: o material das portas, que no resto do jogo só é desenhado em multimesh
	if ResourceLoader.exists("res://map/mats/m_0.tres"):
		out.append(load("res://map/mats/m_0.tres"))
	return out

## materiais únicos de tudo que desenha embaixo das raízes (mais os extras), pelo shader que cada um gera
static func coletar(raizes: Array, extras: Array = []) -> Array:
	var vistos := {}
	var sig := {}
	var out: Array = []
	for r in raizes:
		if r == null or not is_instance_valid(r):
			continue
		for n in (r as Node).find_children("*", "GeometryInstance3D", true, false):
			var g := n as GeometryInstance3D
			var inst := g is MultiMeshInstance3D or g is CPUParticles3D or g is GPUParticles3D
			var som := g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for m in _materiais(g):
				_poe(m, inst, som, vistos, sig, out)
	for e in extras:
		if e is Material:
			_poe(e, false, true, vistos, sig, out)
		elif e is Array and (e as Array).size() >= 2 and e[0] is Material:
			_poe(e[0], bool(e[1]), true, vistos, sig, out)
	return out

static func _materiais(g: GeometryInstance3D) -> Array:
	var ms: Array = []
	if g.material_overlay:
		ms.append(g.material_overlay)
	if g.material_override:
		ms.append(g.material_override)
		return ms
	var mesh: Mesh = null
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
	elif g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		mesh = mm.mesh if mm else null
	elif g is CPUParticles3D:
		mesh = (g as CPUParticles3D).mesh
	if mesh == null:
		return ms
	for i in mesh.get_surface_count():
		var m: Material = (g as MeshInstance3D).get_surface_override_material(i) if g is MeshInstance3D else null
		if m == null:
			m = mesh.surface_get_material(i)
		if m:
			ms.append(m)
	return ms

static func _poe(m: Material, inst: bool, som: bool, vistos: Dictionary, sig: Dictionary, out: Array) -> void:
	var id := m.get_instance_id()
	var s: String = sig.get(id, "")
	if s == "":
		s = assinatura(m)
		sig[id] = s
	var k := s + ("|i" if inst else "|m")
	var e = vistos.get(k)
	if e == null:
		vistos[k] = out.size()
		out.append([m, inst, som])
	elif som:
		out[e][2] = true

## o que decide o programa do material: o shader (ShaderMaterial) ou as opções do material padrão (modos, liga/desliga e
## quais texturas existem; cores e números não mudam o programa). A passada seguinte entra junto.
static func assinatura(m: Material) -> String:
	var s := ""
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		s = "S%d" % (sh.get_instance_id() if sh else 0)
	elif m is BaseMaterial3D:
		var p := PackedStringArray([m.get_class()])
		for pr in m.get_property_list():
			if not (int(pr.usage) & PROPERTY_USAGE_STORAGE):
				continue
			var t := int(pr.type)
			if t == TYPE_BOOL or t == TYPE_INT:
				p.append(str(m.get(pr.name)))
			elif t == TYPE_OBJECT and String(pr.name) != "next_pass":
				p.append("1" if m.get(pr.name) != null else "0")
		s = "B" + "|".join(p)
	else:
		s = "O%d" % m.get_instance_id()
	if m.next_pass:
		s += ">" + assinatura(m.next_pass)
	return s

func _process(_dt: float) -> void:
	if acabou:
		return
	var us := Time.get_ticks_usec()
	var qms := (us - _us) / 1000.0 if _us > 0 else 0.0
	_us = us
	_quadro += 1
	if _capa:
		ms_total += qms
	# quadros montando shader não contam para a qualidade nem para a taxa automática (visao.gd): no avião da 1ª
	# partida eles fariam o aparelho parecer fraco
	var vs = main.get("visao") if is_instance_valid(main) else null
	if vs is Node:
		vs.pausar(2.0)
	_t += qms / 1000.0
	# os que já ficaram 2 quadros na tela saem
	while not _vivos.is_empty() and int(_vivos[0][0]) <= _quadro:
		(_vivos.pop_front()[1] as Node).queue_free()
	if _capa and _t > LIMITE_S:
		_sai_capa()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		if _t > LIMITE_S:
			_fim()                  # sem câmera não tem onde desenhar: desiste (a capa sai junto)
		return
	if _base.get_parent() != cam:
		if _base.get_parent():
			_base.get_parent().remove_child(_base)
		cam.add_child(_base)
		_base.position = Vector3(0.0, 0.0, -1.0)
	# lote: cresce com quadro rápido (cache), diminui com quadro lento (montando de verdade)
	if qms > 0.0:
		if qms < 45.0:
			_lote = mini(_lote * 2, LOTE_MAX)
		elif qms > 180.0:
			_lote = maxi(_lote / 2, 1)
	if not _capa:
		_lote = 1                   # no avião: no máximo um programa novo por quadro
	var total := fila.size() * _por
	var n := 0
	while _i < total and n < _lote:
		_desenha(fila[_i / _por], _sem if _i % _por == 0 else _com)
		_i += 1
		n += 1
	if _i >= total and _vivos.is_empty():
		_fim()

## um desenho: o material num pedacinho (malha ou multimesh), no grupo sem luz ou no com a luz pontual
func _desenha(e: Array, pai: Node3D) -> void:
	var m: Material = e[0]
	var inst: bool = e[1]
	var som: bool = _sombra and bool(e[2])
	var g: GeometryInstance3D
	if inst:
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = _mm
		g = mmi
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = _quad
		g = mi
	g.material_override = m
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if som else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.extra_cull_margin = 0.0
	pai.add_child(g)
	_vivos.append([_quadro + 2, g])
	desenhados += 1

func _sai_capa() -> void:
	if not _capa:
		return
	_capa = false
	load("res://scripts/loading.gd").uncover()

func _fim() -> void:
	acabou = true
	ultimo = {"itens": fila.size(), "desenhados": desenhados, "ms_capa": ms_total, "quadros": _quadro, "s": _t, "luz": _por == 2}
	_sai_capa()
	for v in _vivos:
		(v[1] as Node).queue_free()
	_vivos.clear()
	if _base:
		_base.queue_free()
	fila.clear()
	queue_free()
