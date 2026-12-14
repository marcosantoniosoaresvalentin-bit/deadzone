## CAIXA 3D QUE ABRE (usada em caixa_tela.gd): o modelo da caixa do jogo (assets/items/lootbox.glb) cortado na emenda
## de verdade (tools/build_caixa_abre.gd), com a tampa presa na dobradiça de trás, a pintura de cada caixa
## (caixas.gd aparencia) e a luz de dentro.
##  - tampa: ângulo da tampa em graus (0 = fechada; aberta fica em ~105, encostada para trás).
##  - brilho: luz de dentro (0 a 1): o forro acende na cor da caixa e a luz ilumina o lado de dentro.
## Só o lado de dentro (borda, paredes, fundo, forro da tampa) recebe a luz de dentro (camada L_DENTRO), para ela
## não vazar pela casca.
## Uso: var c = load("res://scripts/caixa3d.gd").nova("rk1", cor)
extends Node3D

const CX = preload("res://scripts/caixas.gd")
const DIR := "res://assets/items/caixa/"
const L_FORA := 1
const L_DENTRO := 2
const BORDA := [Color(0.075, 0.075, 0.08), Color(0.22, 0.15, 0.055), Color(0.2, 0.21, 0.23), Color(0.19, 0.1, 0.06)]
const BASE := -0.33          # onde a caixa encosta no chão
const BOCA := 0.21           # altura da boca (a emenda)

var tampa := 0.0:
	set(v):
		tampa = v
		if _dob:
			_dob.rotation.z = deg_to_rad(v)
var brilho := 0.0:
	set(v):
		brilho = maxf(v, 0.0)
		for m in _forros:
			(m as ShaderMaterial).set_shader_parameter("brilho", brilho)
		if _luz:
			_luz.visible = brilho > 0.01
			_luz.light_energy = brilho * 1.3
var cor_luz := Color(1.0, 0.85, 0.4)

var _dob: Node3D
var _luz: OmniLight3D
var _forros: Array = []

static func nova(k: String, cor: Color) -> Node3D:
	var c = load("res://scripts/caixa3d.gd").new()
	c._monta(k, cor)
	return c

func _monta(k: String, cor: Color) -> void:
	var ap := CX.aparencia(k)
	cor_luz = cor.lerp(Color.WHITE, 0.3)
	var casca := ShaderMaterial.new()
	casca.shader = load(DIR + "casca.gdshader")
	casca.set_shader_parameter("tex_cor", load("res://assets/items/lootbox_lootbox_1.jpg"))
	casca.set_shader_parameter("tex_relevo", load("res://assets/items/lootbox_lootbox_0.jpg"))
	var t: Color = ap.tinta
	casca.set_shader_parameter("pintura", Vector3(t.r, t.g, t.b))
	casca.set_shader_parameter("metal", int(ap.metal))
	var borda := StandardMaterial3D.new()
	borda.albedo_color = BORDA[clampi(int(ap.metal), 0, 3)]
	borda.metallic = 0.6
	borda.roughness = 0.5
	var f_corpo := _forro(0.0)
	var f_tampa := _forro(1.0)
	add_child(_mi("corpo", L_FORA, [casca]))
	add_child(_mi("corpo_dentro", L_DENTRO, [borda, f_corpo]))
	var tm: Mesh = load(DIR + "tampa.res")
	_dob = Node3D.new()
	_dob.position = tm.get_meta("dobradica", Vector3(-0.306, BOCA, 0.0))
	add_child(_dob)
	_dob.add_child(_mi("tampa", L_FORA, [casca]))
	_dob.add_child(_mi("tampa_dentro", L_DENTRO, [borda, f_tampa]))
	_luz = OmniLight3D.new()
	_luz.position = Vector3(0.0, 0.0, 0.0)
	_luz.light_color = cor_luz
	_luz.omni_range = 1.7
	_luz.omni_attenuation = 1.1
	_luz.light_cull_mask = L_DENTRO
	_luz.light_specular = 0.6
	add_child(_luz)
	brilho = 0.0
	tampa = 0.0

func _forro(ovo: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "forro.gdshader")
	m.set_shader_parameter("luz", cor_luz)
	m.set_shader_parameter("ovo", ovo)
	m.set_shader_parameter("emite", 1.0 if ovo < 0.5 else 0.06)
	_forros.append(m)
	return m

func _mi(nome: String, camada: int, mats: Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = load(DIR + nome + ".res")
	mi.layers = camada
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in mini(mats.size(), mi.mesh.get_surface_count()):
		mi.set_surface_override_material(i, mats[i])
	return mi
