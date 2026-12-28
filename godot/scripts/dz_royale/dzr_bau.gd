## BAÚS 3D DO DZ ROYALE (os sorteios de roupas, armas e veículos): três peças originais, feitas em código (a de roupas
## usa a caixa do jogo, assets/items/caixa/), para o palco 3D da interface (dzr_palco.gd). Origem no chão, no meio da
## peça; a frente fica para +Z (a câmera fica em +Z, um pouco de lado e de cima: camera_fechado() / camera_aberto()).
##  - "roupas": a caixa do jogo pintada de grafite, com o metal em ouro, costuras violeta acesas e, na tampa, um
##    medalhão com uma jaqueta de neon e o anel de travas. Abrindo: a tampa sobe na dobradiça e uma coluna de luz sai
##    de dentro (violeta, virando a cor da raridade).
##  - "armas": um estojo tecnológico preto e azul elétrico, com cantoneiras de prata e a mira no medalhão da frente.
##    Abrindo: as duas tampas de cima viram para os lados (asa de gaivota), um núcleo de energia sobe (esfera e três
##    anéis girando em sentidos contrários) e projeta um cone holográfico; a arma aparece no alto do cone.
##  - "veiculos": uma cápsula industrial (preta, ouro e laranja elétrico) numa base octogonal com faixas de perigo.
##    As três travas da emenda acendem e abrem; as duas metades giram para trás nas dobradiças e a plataforma
##    redonda de dentro sobe girando, com o veículo em cima (escala_veiculo()).
##  - Todas ficam num pedestal (ou base) com sombra de contato e anel de luz no chão.
## Propriedades para animar de fora (tween_property): todas de 0 a 1, os efeitos seguem na hora.
##  - energia: linhas de energia correndo pela pintura, costuras, faixas e o anel do chão acendem.
##  - travas: as travas acendem uma a uma (vermelho -> cor da categoria, com um estalo de luz).
##  - vibrar: a peça treme (amplitude); a tampa da caixa bate.
##  - abrir: abre (tampa / tampas e núcleo / metades e plataforma), a luz de dentro e o prêmio sobem.
##  - cor_raridade: a cor da luz de dentro, do feixe e das faíscas quando abre.
##  - girar: giro do prêmio (rad/s) depois de aberto (0 = parado).
## marcador(): onde pôr o prêmio (ele sobe, cresce e gira junto). encaixar(no, caixa) põe um modelo no marcador no
## tamanho certo para a categoria (caixa = AABB do modelo no espaço dele).
## Uso: var bau = load("res://scripts/dz_royale/dzr_bau.gd").novo("armas")
extends Node3D

const SH_CASCA := preload("res://assets/dz_royale/props/dzr_casca.gdshader")
const SH_NEON := preload("res://assets/dz_royale/props/dzr_neon.gdshader")
const SH_LUZ := preload("res://assets/dz_royale/props/dzr_luz.gdshader")
const SH_HALO := preload("res://assets/dz_royale/props/dzr_halo.gdshader")
const SH_EMBLEMA := preload("res://assets/dz_royale/props/dzr_emblema.gdshader")
const CAIXA := "res://assets/items/caixa/"

# paleta do DZ ROYALE
const GRAFITE := Color("111218")
const ROXO := Color("A020F0")
const VIOLETA := Color("C12CFF")
const OURO := Color("D4A62E")
const PRATA := Color("C7CBD4")
const AZUL := Color("00BFFF")
const VERMELHO := Color("FF334F")
const LARANJA := Color("FF6A10")

const CATS := ["roupas", "armas", "veiculos"]
# câmera sugerida (pos, alvo, fov) com a peça fechada e aberta (prêmio à mostra)
const CAMERAS := {
	"roupas": [[Vector3(0.75, 1.51, 2.8), Vector3(0.0, 0.4, 0.0), 30.0], [Vector3(0.75, 1.71, 3.54), Vector3(0.0, 0.74, 0.0), 32.0]],
	"armas": [[Vector3(0.78, 1.33, 2.71), Vector3(0.0, 0.3, 0.0), 30.0], [Vector3(0.79, 1.66, 3.72), Vector3(0.0, 0.78, 0.0), 32.0]],
	"veiculos": [[Vector3(1.04, 1.87, 3.61), Vector3(0.0, 0.5, 0.0), 30.0], [Vector3(1.04, 1.87, 4.18), Vector3(0.0, 0.55, 0.0), 32.0]],
}
# tamanho do prêmio no marcador (maior medida, em metros) por categoria
const TAM_PREMIO := {"roupas": 0.62, "armas": 0.95, "veiculos": 1.25}
const VEICULO_REF := 4.0                     # comprimento de referência de um veículo (m)

# caixa do jogo (caixa3d.gd): o pé, a boca e a dobradiça
const CX_BASE := -0.33
const CX_BOCA := 0.21
const PED_H := 0.1                           # altura do pedestal (roupas e armas)
# anéis do núcleo das armas: eixo de giro (no espaço de cada anel) e velocidade relativa (sentidos contrários)
const EIXOS_ANEIS := [Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(0.7071, 0.0, 0.7071)]
const VEL_ANEIS := [1.0, -1.3, 1.65]

var cat := ""
var energia := 0.0:
	set(v):
		energia = clampf(v, 0.0, 1.0)
		_set_energia()
var travas := 0.0:
	set(v):
		travas = clampf(v, 0.0, 1.0)
		_set_travas()
var vibrar := 0.0:
	set(v):
		vibrar = clampf(v, 0.0, 1.0)
var abrir := 0.0:
	set(v):
		abrir = clampf(v, 0.0, 1.0)
		_set_abrir()
var cor_raridade := Color(1.0, 0.71, 0.23):
	set(v):
		cor_raridade = v
		_set_abrir()
var girar := 0.45
## armas: 0 a 1, o projetor falha (o cone e a luz de cima apagam; o resultado "nada")
var falha := 0.0:
	set(v):
		falha = clampf(v, 0.0, 1.0)
		_set_abrir()
const COR_FALHA := Color("ff334f")           # o núcleo quando o projetor falha

var _pronto := false
var _cor := VIOLETA                          # cor da categoria
var _t := 0.0
var _corpo: Node3D                           # tudo o que treme
var _marc: Node3D
var _giro := 0.0
var _parado := true
var _m_energia: Array = []                   # materiais com "energia"
var _m_travas: Array = []                    # materiais com "travas"
var _m_abrir: Array = []                     # materiais com "abrir"
var _p := {}                                 # peças de cada categoria (nós e materiais)

static var _malhas := {}                     # malhas feitas em código (uma vez por categoria)

static func novo(c: String) -> Node3D:
	var b = load("res://scripts/dz_royale/dzr_bau.gd").new()
	b._montar(c if c in CATS else "roupas")
	return b

## onde pôr o prêmio (filho dele): sobe, cresce e gira junto com a abertura
func marcador() -> Node3D:
	return _marc

## armas: o cone de luz do projetor no mundo [vértice embaixo, meio do topo, raio de baixo, raio de cima] (vazio
## nas outras categorias ou com o cone apagado); o holograma da arma cabe dentro dele
func feixe() -> Array:
	if not _p.has("cone"):
		return []
	var mc: MeshInstance3D = _p.cone
	var cm := mc.mesh as CylinderMesh
	if not mc.visible or cm == null:
		return []
	var gt := mc.global_transform
	var meio := cm.height * 0.5
	var sx := gt.basis.x.length()
	return [gt * Vector3(0.0, -meio, 0.0), gt * Vector3(0.0, meio, 0.0), cm.bottom_radius * sx, cm.top_radius * sx]

## escala para um veículo de VEICULO_REF (4 m) de comprimento caber na plataforma (as pontas passam um pouco)
func escala_veiculo() -> float:
	return TAM_PREMIO["veiculos"] / VEICULO_REF

## câmera sugerida: {pos, alvo, fov}
func camera_fechado() -> Dictionary:
	var c: Array = CAMERAS[cat][0]
	return {"pos": c[0], "alvo": c[1], "fov": c[2]}

func camera_aberto() -> Dictionary:
	var c: Array = CAMERAS[cat][1]
	return {"pos": c[0], "alvo": c[1], "fov": c[2]}

## põe o modelo no marcador no tamanho da categoria (TAM_PREMIO: a maior medida do modelo; tamanho > 0 troca).
## caixa = AABB do modelo no espaço dele. Devolve o pivô (filho do marcador) com o modelo dentro: o pivô fica no meio
## do modelo (nos veículos, no meio do chão dele, assentado na plataforma), então dá para girar o pivô (ex.: arma de
## lado: pivo.rotation.y = PI / 2) sem tirar o modelo do lugar.
func encaixar(no: Node3D, caixa: AABB, tamanho := -1.0) -> Node3D:
	var t := tamanho if tamanho > 0.0 else float(TAM_PREMIO[cat])
	var maior := maxf(caixa.size.x, maxf(caixa.size.y, caixa.size.z))
	var piv := Node3D.new()
	piv.name = "Premio"
	piv.scale = Vector3.ONE * (t / maxf(maior, 0.001))
	var c := caixa.get_center()
	no.position = Vector3(-c.x, -caixa.position.y, -c.z) if cat == "veiculos" else -c
	if no.get_parent():
		no.get_parent().remove_child(no)
	piv.add_child(no)
	_marc.add_child(piv)
	return piv

# ---------------------------------------------------------------- montagem

func _montar(c: String) -> void:
	cat = c
	name = "Bau_" + c
	_corpo = Node3D.new()
	_corpo.name = "Corpo"
	add_child(_corpo)
	_marc = Node3D.new()
	_marc.name = "Marcador"
	match cat:
		"roupas":
			_cor = VIOLETA
			_monta_roupas()
		"armas":
			_cor = AZUL
			_monta_armas()
		"veiculos":
			_cor = LARANJA
			_monta_veiculos()
	_pronto = true
	_set_energia()
	_set_travas()
	_set_abrir()

func _process(dt: float) -> void:
	if not _pronto:
		return
	_t += dt
	# tremor: senos rápidos com frequências diferentes (parece aleatório) e um tranco de vez em quando
	if vibrar > 0.001:
		var a := vibrar * vibrar
		var tr := 0.6 + 0.4 * absf(sin(_t * 7.3))
		_corpo.position = Vector3(sin(_t * 61.0) * 0.006, absf(sin(_t * 47.0)) * 0.005, sin(_t * 53.0 + 1.3) * 0.004) * a * tr
		_corpo.rotation = Vector3(sin(_t * 43.0) * 0.012, sin(_t * 37.0) * 0.01, sin(_t * 57.0 + 0.7) * 0.014) * a * tr
		_parado = false
	elif not _parado:
		_corpo.position = Vector3.ZERO
		_corpo.rotation = Vector3.ZERO
		_parado = true
	match cat:
		"roupas":
			_tampa_roupas()
		"armas":
			# o projetor que falhou para de girar
			var vel := (0.4 + 2.6 * energia + 1.5 * abrir) * (1.0 - falha)
			for i in (_p.aneis as Array).size():
				(_p.aneis[i] as Node3D).rotate_object_local(EIXOS_ANEIS[i], dt * vel * VEL_ANEIS[i])
			(_p.giros as Node3D).rotate_y(dt * (0.3 + energia * 1.2) * (1.0 - falha))
	# o prêmio gira depois de aberto
	var g := girar * smoothstep(0.55, 1.0, abrir)
	if g > 0.0:
		_giro += dt * g
		if cat == "veiculos":
			(_p.plataforma as Node3D).rotation.y = _giro
		else:
			_marc.rotation.y = _giro

# ---------------------------------------------------------------- roupas (a caixa do jogo)

func _monta_roupas() -> void:
	_pedestal(_cor)
	var cx := Node3D.new()
	cx.name = "Caixa"
	cx.position = Vector3(0.0, PED_H - CX_BASE, 0.0)
	cx.rotation.y = -PI * 0.5                    # a frente da caixa (+X) para +Z
	_corpo.add_child(cx)
	var casca := _mat(SH_CASCA, {"modo": 1, "tex_cor": load("res://assets/items/lootbox_lootbox_1.jpg"),
		"tex_relevo": load("res://assets/items/lootbox_lootbox_0.jpg"), "pintura": Vector3(0.07, 0.068, 0.088),
		"metalico": 0.4, "aspereza": 0.44, "ouro_met": 0.78, "ouro_rug": 0.28, "cor_energia": _cor,
		"padrao": 0, "escala_padrao": 16.0, "costura_y": CX_BOCA - 0.004, "costura_larg": 0.009, "costura_base": 0.4,
		"cor_borda": Color(0.62, 0.3, 1.0), "borda": 0.3}, true)
	var casca_t := _mat(SH_CASCA, {"modo": 1, "tex_cor": load("res://assets/items/lootbox_lootbox_1.jpg"),
		"tex_relevo": load("res://assets/items/lootbox_lootbox_0.jpg"), "pintura": Vector3(0.07, 0.068, 0.088),
		"metalico": 0.4, "aspereza": 0.44, "ouro_met": 0.78, "ouro_rug": 0.28, "cor_energia": _cor,
		"padrao": 0, "escala_padrao": 16.0, "costura_y": 0.004, "costura_larg": 0.009, "costura_base": 0.4,
		"cor_borda": Color(0.62, 0.3, 1.0), "borda": 0.3}, true)
	var borda := _mat(SH_CASCA, {"cor": Color(0.05, 0.048, 0.06), "metalico": 0.5, "aspereza": 0.45})
	var forro_c := _forro(false)
	var forro_t := _forro(true)
	cx.add_child(_mi_res("corpo", [casca]))
	cx.add_child(_mi_res("corpo_dentro", [borda, forro_c]))
	var tm: Mesh = load(CAIXA + "tampa.res")
	var dob := Node3D.new()
	dob.position = tm.get_meta("dobradica", Vector3(-0.306, CX_BOCA, 0.0))
	cx.add_child(dob)
	dob.add_child(_mi_res("tampa", [casca_t]))
	dob.add_child(_mi_res("tampa_dentro", [borda, forro_t]))
	# medalhão na tampa (no meio do painel de cima, entre as faixas de metal): "cima" do desenho para a dobradiça
	var med := _medalhao(0.15, 0, 6, false)
	med.position = Vector3(0.31, 0.1, 0.0)
	med.rotation.y = PI * 0.5
	dob.add_child(med)
	_p.dob = dob
	_p.forros = [forro_c, forro_t]
	# luz de dentro: coluna que sai da boca, halo e faíscas
	var boca_y := PED_H - CX_BASE + CX_BOCA
	var feixe := _feixe(Vector3(0.0, boca_y - 0.04, 0.0), 1.5, 0.3, 0.42)
	feixe.scale = Vector3(1.45, 1.0, 0.9)
	_p.feixe = feixe
	_p.halo = _halo(Vector3(0.0, boca_y + 0.05, 0.0), 1.3)
	_faiscas({"pos": Vector3(0.0, PED_H + 0.01, 0.0), "anel": Vector2(0.6, 0.68), "vel": Vector2(0.1, 0.28)},
		{"pos": Vector3(0.0, boca_y - 0.02, 0.0), "caixa": Vector3(0.36, 0.02, 0.2), "vel": Vector2(0.45, 1.0)})
	_marc.position = Vector3(0.0, boca_y, 0.0)
	add_child(_marc)
	_p.boca_y = boca_y

## forro de dentro (o da caixa do jogo): o do corpo acende com a luz de dentro; o da tampa quase não
func _forro(tampa: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(CAIXA + "forro.gdshader")
	m.set_shader_parameter("luz", _cor)
	m.set_shader_parameter("ovo", 0.0)                 # espuma lisa (a de caixa de ovo faz listras de longe)
	m.set_shader_parameter("emite", 0.05 if tampa else 1.0)
	return m

func _tampa_roupas() -> void:
	var a := 104.0 * _suave(0.04, 0.62, abrir)
	# batidas por dentro com o tremor (a tampa pula um pouco e cai)
	if vibrar > 0.001 and abrir < 0.3:
		a += vibrar * 4.5 * pow(absf(sin(_t * 9.0)), 6.0)
	(_p.dob as Node3D).rotation.z = deg_to_rad(a)

# ---------------------------------------------------------------- armas (estojo tecnológico)

func _monta_armas() -> void:
	_pedestal(_cor)
	var y0 := PED_H
	var grafite := _mat(SH_CASCA, {"cor": Color(0.055, 0.058, 0.07), "metalico": 0.55, "aspereza": 0.34,
		"cor_energia": _cor, "padrao": 1, "escala_padrao": 26.0, "linha_base": 0.05, "cor_borda": Color(0.3, 0.7, 1.0),
		"borda": 0.28}, true)
	var prata := _mat(SH_CASCA, {"cor": Color(0.66, 0.68, 0.73), "metalico": 1.0, "aspereza": 0.17, "escovado": 0.1,
		"cor_borda": Color(0.4, 0.75, 1.0), "borda": 0.1}, true)
	var escuro := _mat(SH_CASCA, {"cor": Color(0.025, 0.026, 0.032), "metalico": 0.3, "aspereza": 0.5})
	var baixo := _mat(SH_CASCA, {"cor": Color(0.03, 0.032, 0.04), "metalico": 0.4, "aspereza": 0.42,
		"cor_energia": _cor, "padrao": 0, "escala_padrao": 30.0, "linha_base": 0.12}, true)
	var neon := _mat(SH_NEON, {"modo": 0, "cor": _cor, "base": 0.55, "forca": 1.5, "eixo": Vector3(1, 0, 0), "vel": 0.9,
		"periodo": 0.35}, true)
	var M: Dictionary = _malhas.get("armas", {})
	if M.is_empty():
		var b := MB.new()
		# corpo: sapata escura embaixo e o corpo chanfrado
		b.caixa(Vector3(0.92, 0.035, 0.56), 0.01, Vector3(0.0, y0 + 0.0175, 0.0))
		b.caixa(Vector3(1.0, 0.28, 0.62), 0.035, Vector3(0.0, y0 + 0.035 + 0.14, 0.0))
		M.corpo = b.malha()
		b = MB.new()
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				b.caixa(Vector3(0.11, 0.3, 0.11), 0.025, Vector3(0.47 * sx, y0 + 0.035 + 0.14, 0.285 * sz))
		# frisos de prata na frente e atrás do tampo (entre as cantoneiras) e as dobradiças das tampas
		for sz in [-1.0, 1.0]:
			b.caixa(Vector3(0.82, 0.012, 0.022), 0.004, Vector3(0.0, y0 + 0.315 + 0.006, 0.288 * sz))
		for sx in [-1.0, 1.0]:
			b.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.468 * sx, y0 + 0.318, 0.0))
			b.torno(PackedVector2Array([Vector2(0.0, -0.2), Vector2(0.011, -0.2), Vector2(0.013, -0.19), Vector2(0.013, 0.19),
				Vector2(0.011, 0.2), Vector2(0.0, 0.2)]), 16)
		# emissor (aparece quando as tampas abrem): aro de prata
		b.xf = Transform3D(Basis(), Vector3(0.0, y0 + 0.315, 0.0))
		b.torno(PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.2, 0.008), Vector2(0.19, 0.014), Vector2(0.155, 0.014),
			Vector2(0.15, 0.0)]), 40)
		M.prata = b.malha()
		b = MB.new()
		b.xf = Transform3D(Basis(), Vector3(0.0, y0 + 0.315, 0.0))
		b.torno(PackedVector2Array([Vector2(0.15, 0.002), Vector2(0.0, 0.002)]), 40)
		M.lente = b.malha()
		b = MB.new()
		# faixa de luz embaixo da fresta das tampas, faixas da frente e frisos dos lados
		b.caixa(Vector3(0.014, 0.004, 0.44), 0.0, Vector3(0.0, y0 + 0.316, 0.0))
		for sx in [-1.0, 1.0]:
			b.caixa(Vector3(0.24, 0.012, 0.006), 0.002, Vector3(0.24 * sx, y0 + 0.035 + 0.14, 0.311))
			for i in 3:
				b.caixa(Vector3(0.006, 0.01, 0.3), 0.002, Vector3(0.501 * sx, y0 + 0.13 + 0.05 * i, 0.0))
		b.xf = Transform3D(Basis(), Vector3(0.0, y0 + 0.317, 0.0))
		b.torno(PackedVector2Array([Vector2(0.148, 0.0), Vector2(0.148, 0.004), Vector2(0.136, 0.004)]), 40)
		M.neon = b.malha()
		# tampa de cima (uma; a outra é a mesma girada): da dobradiça (x = 0) para dentro (-x)
		b = MB.new()
		b.caixa(Vector3(0.455, 0.03, 0.45), 0.012, Vector3(-0.2325, 0.015, 0.0))
		M.tampa = b.malha()
		b = MB.new()
		b.caixa(Vector3(0.4, 0.004, 0.41), 0.001, Vector3(-0.23, -0.001, 0.0))
		M.tampa_baixo = b.malha()
		b = MB.new()
		b.caixa(Vector3(0.012, 0.006, 0.33), 0.002, Vector3(-0.36, 0.031, 0.0))
		b.caixa(Vector3(0.3, 0.006, 0.012), 0.002, Vector3(-0.2, 0.031, 0.17))
		b.caixa(Vector3(0.3, 0.006, 0.012), 0.002, Vector3(-0.2, 0.031, -0.17))
		b.caixa(Vector3(0.01, 0.003, 0.34), 0.001, Vector3(-0.1, -0.0045, 0.0))
		b.caixa(Vector3(0.01, 0.003, 0.34), 0.001, Vector3(-0.36, -0.0045, 0.0))
		M.tampa_neon = b.malha()
		# pinos das travas (atravessam a fresta das tampas)
		b = MB.new()
		for i in 3:
			b.cor = Color((i + 0.5) / 3.0, 0, 0)
			b.caixa(Vector3(0.05, 0.012, 0.024), 0.003, Vector3(0.0, 0.0, 0.15 * (i - 1)))
		M.pinos = b.malha()
		_malhas["armas"] = M
	_corpo.add_child(_mi(M.corpo, grafite))
	_corpo.add_child(_mi(M.prata, prata))
	_corpo.add_child(_mi(M.lente, escuro))
	_corpo.add_child(_mi(M.neon, neon))
	var tampas := []
	for s in [1.0, -1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(0.465 * s, y0 + 0.315, 0.0)
		if s < 0.0:
			piv.rotation.y = PI                       # a da esquerda é a mesma, virada
		_corpo.add_child(piv)
		piv.add_child(_mi(M.tampa, grafite))
		piv.add_child(_mi(M.tampa_baixo, baixo))
		piv.add_child(_mi(M.tampa_neon, neon))
		tampas.append(piv)
	_p.tampas = tampas
	var tr := _mat(SH_NEON, {"modo": 1, "cor": _cor, "forca": 2.0, "n_travas": 3.0, "cor_trava": VERMELHO}, true)
	var pinos := _mi(M.pinos, tr)
	pinos.position = Vector3(0.0, y0 + 0.33, 0.0)
	_corpo.add_child(pinos)
	_p.pinos = pinos
	# medalhão da frente (hexágono com a mira)
	var med := _medalhao(0.085, 1, 6, true)
	med.position = Vector3(0.0, y0 + 0.035 + 0.14, 0.312)
	med.rotation.x = PI * 0.5
	_corpo.add_child(med)
	# núcleo de energia: esfera e três anéis (giram em eixos diferentes)
	var nuc := Node3D.new()
	nuc.name = "Nucleo"
	_corpo.add_child(nuc)
	var esf := SphereMesh.new()
	esf.radius = 0.062
	esf.height = 0.124
	esf.radial_segments = 24
	esf.rings = 12
	var m_esf := _mat(SH_NEON, {"modo": 2, "cor": _cor, "miolo": Color(0.85, 0.97, 1.0)}, true)
	nuc.add_child(_mi(esf, m_esf))
	var giros := Node3D.new()
	nuc.add_child(giros)
	var aneis := []
	var m_anel := _mat(SH_NEON, {"modo": 3, "cor": _cor, "miolo": Color(0.85, 0.97, 1.0), "base": 0.5, "forca": 1.4, "vel": 1.5}, true)
	var incl := [Vector3(0.35, 0.0, 0.2), Vector3(-0.6, 0.0, 0.9), Vector3(1.2, 0.4, -0.3)]
	for i in 3:
		var tor := TorusMesh.new()
		var r := 0.12 + 0.038 * i
		tor.inner_radius = r - 0.0065
		tor.outer_radius = r + 0.0065
		tor.rings = 48
		tor.ring_segments = 8
		var base := Node3D.new()
		base.rotation = incl[i]
		giros.add_child(base)
		base.add_child(_mi(tor, m_anel))
		aneis.append(base)
	_p.nucleo = nuc
	_p.giros = giros
	_p.aneis = aneis
	_p.m_esf = m_esf
	_p.m_anel = m_anel
	_p.halo = _halo(Vector3.ZERO, 0.95, nuc)
	# cone holográfico (o vértice no núcleo, abrindo para cima) e o prêmio no alto dele
	var cone := CylinderMesh.new()
	cone.top_radius = 0.56
	cone.bottom_radius = 0.035
	cone.height = 0.82
	cone.radial_segments = 40
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var m_cone := _mat(SH_LUZ, {"modo": 1, "cor": _cor, "forca": 0.0, "y0": -0.41, "y1": 0.41})
	var mc := _mi(cone, m_cone)
	mc.position = Vector3(0.0, 0.0, 0.0)
	_corpo.add_child(mc)
	_p.cone = mc
	_p.m_cone = m_cone
	_p.halo2 = _halo(Vector3(0.0, 1.3, 0.0), 1.2)
	_faiscas({"pos": Vector3(0.0, PED_H + 0.01, 0.0), "anel": Vector2(0.6, 0.68), "vel": Vector2(0.1, 0.28)},
		{"pos": Vector3(0.0, PED_H + 0.66, 0.0), "caixa": Vector3(0.1, 0.02, 0.1), "vel": Vector2(0.36, 0.8)})
	_marc.position = Vector3(0.0, 1.3, 0.0)
	add_child(_marc)

# ---------------------------------------------------------------- veículos (cápsula industrial)

const POD_R := 0.62
const POD_Y0 := 0.193
const POD_Y1 := 0.8
const POD_DOMO := 0.26
const POD_E := 0.024                          # espessura da casca
const BASE_H := 0.17
const PLAT_R := 0.52

func _perfil_pod(r: float, domo: float, y0: float) -> PackedVector2Array:
	var p := PackedVector2Array([Vector2(r, y0), Vector2(r, POD_Y1)])
	for i in range(1, 9):
		var t := float(i) / 8.0 * PI * 0.5
		p.append(Vector2(r * cos(t), POD_Y1 + domo * sin(t)))
	return p

func _monta_veiculos() -> void:
	var M: Dictionary = _malhas.get("veiculos", {})
	if M.is_empty():
		M = _malhas_veiculos()
		_malhas["veiculos"] = M
	var grafite := _mat(SH_CASCA, {"cor": Color(0.05, 0.052, 0.062), "metalico": 0.6, "aspereza": 0.33,
		"cor_energia": _cor, "padrao": 2, "escala_padrao": 36.0, "linha_base": 0.035, "cor_borda": Color(1.0, 0.55, 0.25),
		"borda": 0.22}, true)
	var base := _mat(SH_CASCA, {"cor": Color(0.045, 0.046, 0.054), "metalico": 0.45, "aspereza": 0.42,
		"cor_borda": Color(1.0, 0.55, 0.25), "borda": 0.12}, true)
	var ouro := _mat(SH_CASCA, {"cor": OURO, "metalico": 0.95, "aspereza": 0.26, "escovado": 0.1,
		"cor_borda": Color(1.0, 0.7, 0.3), "borda": 0.1}, true)
	var prata := _mat(SH_CASCA, {"cor": Color(0.66, 0.68, 0.73), "metalico": 1.0, "aspereza": 0.18})
	var topo := _mat(SH_CASCA, {"cor": Color(0.04, 0.041, 0.05), "metalico": 0.55, "aspereza": 0.3,
		"cor_energia": _cor, "padrao": 3, "escala_padrao": 20.0, "linha_base": 0.05}, true)
	var dentro := _mat(SH_CASCA, {"cor": Color(0.03, 0.03, 0.036), "metalico": 0.3, "aspereza": 0.55})
	var listra := _mat(SH_NEON, {"modo": 0, "cor": _cor, "base": 0.35, "forca": 1.3, "eixo": Vector3(0, 1, 0), "vel": 0.8,
		"periodo": 0.6}, true)
	var neon := _mat(SH_NEON, {"modo": 0, "cor": _cor, "base": 0.6, "forca": 1.5, "eixo": Vector3(0, 1, 0), "vel": 1.1,
		"periodo": 0.45}, true)
	var neon_in := _mat(SH_NEON, {"modo": 4, "cor": _cor, "base": 0.08, "forca": 1.7}, false, true)
	add_child(_mi(M.base, base))
	add_child(_mi(M.base_topo, topo))
	add_child(_mi(M.base_ouro, ouro))
	add_child(_mi(M.perigo, listra))
	add_child(_mi(M.base_neon, neon))
	var med := _medalhao(0.055, 2, 6, true)
	med.position = Vector3(0.0, 0.095, 0.94 * cos(PI / 8.0) + 0.003)
	med.rotation.x = PI * 0.5
	add_child(med)
	# plataforma (sobe e gira; o prêmio vai em cima dela)
	var pist := _mi(M.pistao, prata)
	_corpo.add_child(pist)
	_p.pistao = pist
	var plat := Node3D.new()
	plat.name = "Plataforma"
	_corpo.add_child(plat)
	plat.add_child(_mi(M.plat, base))
	plat.add_child(_mi(M.plat_topo, topo))
	plat.add_child(_mi(M.plat_ouro, ouro))
	plat.add_child(_mi(M.plat_neon, neon))
	_p.plataforma = plat
	_marc.position = Vector3(0.0, 0.055, 0.0)
	plat.add_child(_marc)
	# as duas metades (dobradiça atrás, em z = -POD_R)
	var metades := []
	for s in [1.0, -1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(0.0, 0.0, -POD_R)
		_corpo.add_child(piv)
		var h := Node3D.new()
		h.position = Vector3(0.0, 0.0, POD_R)
		if s < 0.0:
			h.rotation.y = PI                         # a esquerda é a direita girada meia volta... em volta do eixo
		piv.add_child(h)
		h.add_child(_mi(M.casca, grafite))
		h.add_child(_mi(M.casca_dentro, dentro))
		h.add_child(_mi(M.casca_ouro, ouro))
		h.add_child(_mi(M.casca_neon, neon))
		h.add_child(_mi(M.casca_luzes, neon_in))
		metades.append(piv)
	_p.metades = metades
	# travas: três fechos de ouro na emenda da frente (presos na metade direita) e as luzes ao lado (na esquerda)
	var fechos := []
	var hd: Node3D = (metades[0] as Node3D).get_child(0)
	var he: Node3D = (metades[1] as Node3D).get_child(0)
	for i in 3:
		var f := Node3D.new()
		f.position = Vector3(0.055, 0.4 + 0.12 * i, POD_R + 0.004)
		hd.add_child(f)
		f.add_child(_mi(M.fecho, ouro))
		fechos.append(f)
	_p.fechos = fechos
	var tr := _mat(SH_NEON, {"modo": 1, "cor": _cor, "forca": 2.0, "n_travas": 3.0, "cor_trava": VERMELHO}, true)
	var luzes := _mi(M.luzes_travas, tr)
	# as luzes foram feitas no lado +x (metade direita); a esquerda é girada meia volta, então elas vão em -x de verdade
	he.add_child(luzes)
	var feixe := _feixe(Vector3(0.0, 0.32, 0.0), 1.35, 0.5, 0.62)
	_p.feixe = feixe
	_p.feixe_k = 0.45
	_p.halo = _halo(Vector3(0.0, 0.62, 0.0), 1.6)
	_faiscas({"pos": Vector3(0.0, BASE_H + 0.01, 0.0), "anel": Vector2(0.7, 0.86), "vel": Vector2(0.1, 0.3)},
		{"pos": Vector3(0.0, BASE_H + 0.25, 0.0), "anel": Vector2(0.42, 0.5), "vel": Vector2(0.5, 1.1)})
	_chao(2.7, 0.4, 0.44)

func _malhas_veiculos() -> Dictionary:
	var M := {}
	var b := MB.new()
	var R0 := 1.0
	var R1 := 0.94
	var c := 0.022
	var o := PI / 8.0
	# base octogonal (degrau embaixo, corpo, chanfro de ouro em cima, tampo)
	b.torno(PackedVector2Array([Vector2(0.0, 0.0), Vector2(R0, 0.0), Vector2(R0, 0.03), Vector2(R1, 0.03)]), 8, false, o, o + TAU)
	b.torno(PackedVector2Array([Vector2(R1, 0.055), Vector2(R1, BASE_H - c)]), 8, false, o, o + TAU)
	M.base = b.malha()
	b = MB.new()
	b.torno(PackedVector2Array([Vector2(R1 - c - 0.03, BASE_H), Vector2(0.0, BASE_H)]), 8, false, o, o + TAU)
	M.base_topo = b.malha()
	b = MB.new()
	b.torno(PackedVector2Array([Vector2(R1, BASE_H - c), Vector2(R1 - c, BASE_H), Vector2(R1 - c - 0.03, BASE_H)]), 8, false, o, o + TAU)
	# anel de vedação de ouro embaixo da cápsula
	b.torno(PackedVector2Array([Vector2(POD_R + 0.03, BASE_H), Vector2(POD_R + 0.03, BASE_H + 0.012),
		Vector2(POD_R + 0.018, BASE_H + 0.02), Vector2(POD_R - 0.04, BASE_H + 0.02)]), 64)
	M.base_ouro = b.malha()
	# faixa de perigo: listras inclinadas acesas na lateral da base (cada listra é um paralelogramo na face)
	b = MB.new()
	var n_lis := 9
	for k in 8:
		var a0 := o + k * TAU / 8.0
		var a1 := a0 + TAU / 8.0
		var p0 := Vector3(R1 * sin(a0), 0.0, R1 * cos(a0))
		var p1 := Vector3(R1 * sin(a1), 0.0, R1 * cos(a1))
		var nf := Vector3(sin((a0 + a1) * 0.5), 0.0, cos((a0 + a1) * 0.5))
		var off := nf * 0.002
		for j in n_lis:
			var t0 := (j + 0.15) / n_lis
			var t1 := (j + 0.55) / n_lis
			var inc := 0.6 / n_lis
			var A := p0.lerp(p1, t0) + Vector3(0, 0.058, 0) + off
			var B := p0.lerp(p1, minf(t1, 1.0)) + Vector3(0, 0.058, 0) + off
			var C := p0.lerp(p1, minf(t1 + inc, 1.0)) + Vector3(0, 0.132, 0) + off
			var D := p0.lerp(p1, minf(t0 + inc, 1.0)) + Vector3(0, 0.132, 0) + off
			if t0 + inc >= 1.0:
				continue
			b.quad(A, B, C, D, nf)
	M.perigo = b.malha()
	b = MB.new()
	b.xf = Transform3D(Basis(), Vector3(0.0, BASE_H + 0.001, 0.0))
	b.torno(PackedVector2Array([Vector2(0.8, 0.0), Vector2(0.775, 0.0)]), 64)
	M.base_neon = b.malha()
	# plataforma
	b = MB.new()
	b.torno(PackedVector2Array([Vector2(0.0, 0.0), Vector2(PLAT_R - 0.01, 0.0), Vector2(PLAT_R, 0.01),
		Vector2(PLAT_R, 0.036)]), 64)
	M.plat = b.malha()
	b = MB.new()
	b.torno(PackedVector2Array([Vector2(PLAT_R - 0.07, 0.05), Vector2(0.0, 0.05)]), 64)
	M.plat_topo = b.malha()
	b = MB.new()
	b.torno(PackedVector2Array([Vector2(PLAT_R, 0.036), Vector2(PLAT_R - 0.014, 0.05), Vector2(PLAT_R - 0.05, 0.05)]), 64)
	M.plat_ouro = b.malha()
	b = MB.new()
	b.torno(PackedVector2Array([Vector2(PLAT_R - 0.05, 0.05), Vector2(PLAT_R - 0.07, 0.05)]), 64)
	M.plat_neon = b.malha()
	b = MB.new()
	b.torno(PackedVector2Array([Vector2(0.16, 0.0), Vector2(0.16, 1.0), Vector2(0.0, 1.0)]), 32)
	M.pistao = b.malha()
	# metade da cápsula (a direita, x > 0: ângulos de 0 a PI); a esquerda é a mesma girada
	var fora := _perfil_pod(POD_R, POD_DOMO, POD_Y0)
	var dent := _perfil_pod(POD_R - POD_E, POD_DOMO - POD_E, POD_Y0)
	b = MB.new()
	b.torno(fora, 48, true, 0.0, PI)
	M.casca = b.malha()
	b = MB.new()
	b.torno(dent, 48, true, 0.0, PI, true)
	# fundo da borda de baixo (entre a casca de fora e a de dentro)
	b.torno(PackedVector2Array([Vector2(POD_R - POD_E, POD_Y0), Vector2(POD_R, POD_Y0)]), 48, true, 0.0, PI)
	M.casca_dentro = b.malha()
	# faixas de ouro em volta (param antes da emenda)
	b = MB.new()
	for y in [0.29, 0.75]:
		b.torno(PackedVector2Array([Vector2(POD_R, y - 0.022), Vector2(POD_R + 0.012, y - 0.012), Vector2(POD_R + 0.012, y + 0.012),
			Vector2(POD_R, y + 0.022)]), 48, false, 0.05, PI - 0.05)
	# coroa no alto do domo
	b.torno(PackedVector2Array([Vector2(0.14, POD_Y1 + POD_DOMO - 0.03), Vector2(0.14, POD_Y1 + POD_DOMO + 0.02),
		Vector2(0.12, POD_Y1 + POD_DOMO + 0.035), Vector2(0.0, POD_Y1 + POD_DOMO + 0.035)]), 32, false, 0.0, PI)
	M.casca_ouro = b.malha()
	# bordas da emenda (o corte entre a casca de fora e a de dentro) e o friso aceso da frente: neon
	b = MB.new()
	for a in [0.0, PI]:
		var nr := Vector3(-1.0, 0.0, 0.0)
		for i in fora.size() - 1:
			var P0 := Vector3(0.0, fora[i].y, fora[i].x * cos(a))
			var P1 := Vector3(0.0, fora[i + 1].y, fora[i + 1].x * cos(a))
			var Q0 := Vector3(0.0, dent[i].y, dent[i].x * cos(a))
			var Q1 := Vector3(0.0, dent[i + 1].y, dent[i + 1].x * cos(a))
			b.quad(P0, P1, Q1, Q0, nr)
	var fr2 := _perfil_pod(POD_R + 0.003, POD_DOMO + 0.003, POD_Y0 + 0.01)
	b.torno(fr2, 900, true, 0.0, 0.022)
	b.torno(fr2, 900, true, PI - 0.022, PI)
	M.casca_neon = b.malha()
	# luzes de dentro: faixas em pé na casca de dentro
	b = MB.new()
	var dl := _perfil_pod(POD_R - POD_E - 0.002, POD_DOMO - POD_E - 0.002, POD_Y0 + 0.05)
	dl.resize(5)
	for a in [PI * 0.25, PI * 0.5, PI * 0.75]:
		b.torno(dl, 1200, true, a - 0.018, a + 0.018, true)
	M.casca_luzes = b.malha()
	# fecho (preso pela ponta direita: gira para fora)
	b = MB.new()
	b.caixa(Vector3(0.11, 0.05, 0.03), 0.008, Vector3(-0.055, 0.0, 0.015))
	b.caixa(Vector3(0.03, 0.06, 0.03), 0.006, Vector3(0.0, 0.0, 0.012))
	M.fecho = b.malha()
	# luzes das travas (ao lado de cada fecho, feitas em +x e usadas na metade esquerda girada)
	b = MB.new()
	for i in 3:
		b.cor = Color((i + 0.5) / 3.0, 0, 0)
		b.xf = Transform3D(Basis(Vector3.UP, PI - 0.13), Vector3.ZERO)
		b.caixa(Vector3(0.018, 0.036, 0.008), 0.003, Vector3(0.0, 0.4 + 0.12 * i, POD_R + 0.003))
	M.luzes_travas = b.malha()
	return M

# ---------------------------------------------------------------- peças comuns

## pedestal octogonal (roupas e armas): degrau embaixo, faixa de luz na lateral, chanfro de ouro em cima
func _pedestal(cor: Color) -> void:
	var M: Dictionary = _malhas.get("pedestal", {})
	if M.is_empty():
		var R0 := 0.77
		var R1 := 0.72
		var c := 0.018
		var o := PI / 8.0
		var b := MB.new()
		b.torno(PackedVector2Array([Vector2(0.0, 0.0), Vector2(R0, 0.0), Vector2(R0, 0.024), Vector2(R1, 0.024),
			Vector2(R1, PED_H - c)]), 8, false, o, o + TAU)
		M.corpo = b.malha()
		b = MB.new()
		b.torno(PackedVector2Array([Vector2(R1 - c - 0.025, PED_H), Vector2(0.0, PED_H)]), 8, false, o, o + TAU)
		M.topo = b.malha()
		b = MB.new()
		b.torno(PackedVector2Array([Vector2(R1, PED_H - c), Vector2(R1 - c, PED_H), Vector2(R1 - c - 0.025, PED_H)]), 8, false, o, o + TAU)
		M.ouro = b.malha()
		b = MB.new()
		b.torno(PackedVector2Array([Vector2(R1 + 0.003, 0.046), Vector2(R1 + 0.003, 0.058)]), 8, false, o, o + TAU)
		b.xf = Transform3D(Basis(), Vector3(0.0, PED_H + 0.0012, 0.0))
		b.torno(PackedVector2Array([Vector2(0.62, 0.0), Vector2(0.6, 0.0)]), 8, false, o, o + TAU)
		M.neon = b.malha()
		_malhas["pedestal"] = M
	var g := _mat(SH_CASCA, {"cor": Color(0.045, 0.046, 0.056), "metalico": 0.5, "aspereza": 0.36,
		"cor_borda": cor.lerp(Color.WHITE, 0.3), "borda": 0.14}, true)
	var topo := _mat(SH_CASCA, {"cor": Color(0.04, 0.041, 0.05), "metalico": 0.55, "aspereza": 0.3,
		"cor_energia": cor, "padrao": 3, "escala_padrao": 22.0, "linha_base": 0.05}, true)
	var ouro := _mat(SH_CASCA, {"cor": OURO, "metalico": 0.95, "aspereza": 0.25, "escovado": 0.1})
	var neon := _mat(SH_NEON, {"modo": 0, "cor": cor, "base": 0.45, "forca": 1.4, "eixo": Vector3(1, 0, 0.3), "vel": 0.6,
		"periodo": 0.7}, true)
	add_child(_mi(M.corpo, g))
	add_child(_mi(M.topo, topo))
	add_child(_mi(M.ouro, ouro))
	add_child(_mi(M.neon, neon))
	_chao(2.2, 0.4, 0.4)

## sombra de contato e anel de luz no chão (quadrado deitado de lado l)
func _chao(l: float, r_sombra: float, r_anel: float) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(l, l)
	q.orientation = PlaneMesh.FACE_Y
	var m := _mat(SH_LUZ, {"modo": 2, "cor": _cor, "forca": 1.0, "sombra": 0.62, "r_sombra": r_sombra, "r_anel": r_anel,
		"anel": 0.0})
	var mi := _mi(q, m)
	mi.position.y = 0.002
	add_child(mi)
	_p.m_chao = m

## coluna de luz (feixe) com a base em p
func _feixe(p: Vector3, alto: float, r0: float, r1: float) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r0
	c.height = alto
	c.radial_segments = 32
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	var m := _mat(SH_LUZ, {"modo": 0, "cor": _cor, "forca": 0.0, "y0": -alto * 0.5, "y1": alto * 0.5})
	var mi := _mi(c, m)
	mi.position = p + Vector3(0.0, alto * 0.5, 0.0)
	mi.visible = false
	_corpo.add_child(mi)
	_p.m_feixe = m
	_p.feixe_y0 = p.y
	_p.feixe_h = alto
	return mi

func _halo(p: Vector3, tam: float, pai: Node3D = null) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	var m := _mat(SH_HALO, {"cor": _cor, "forca": 0.0})
	var mi := _mi(q, m)
	mi.position = p
	mi.visible = false
	(pai if pai else _corpo).add_child(mi)
	return mi

## faíscas: duas formas de soltar (cada uma {pos, caixa ou anel (raio de dentro, de fora), vel (mín, máx)}):
## motes = energia subindo devagar em volta da peça (energia > 0.3, fechada); feixe = saindo de dentro (abrindo)
func _faiscas(motes: Dictionary, feixe: Dictionary) -> CPUParticles3D:
	var f := CPUParticles3D.new()
	f.amount = 26
	f.lifetime = 1.5
	f.local_coords = false
	f.direction = Vector3.UP
	f.spread = 10.0
	f.gravity = Vector3(0.0, 0.15, 0.0)
	f.scale_amount_min = 0.45
	f.scale_amount_max = 1.0
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.15, Color(1, 1, 1, 1))
	g.add_point(0.6, Color(1, 1, 1, 0.7))
	f.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	f.mesh = q
	var m := _mat(SH_LUZ, {"modo": 3, "cor": _cor, "forca": 1.6})
	f.material_override = m
	f.emitting = false
	_corpo.add_child(f)
	_p.m_faiscas = m
	_p.faiscas = f
	_p.fa_motes = motes
	_p.fa_feixe = feixe
	_p.fa_modo = -1
	return f

## escolhe a forma de soltar as faíscas pelo estado (0 nada, 1 motes, 2 feixe)
func _faiscas_estado() -> void:
	if not _p.has("faiscas"):
		return
	var f: CPUParticles3D = _p.faiscas
	var modo := 2 if abrir > 0.22 else (1 if energia > 0.3 else 0)
	if modo == int(_p.fa_modo):
		return
	_p.fa_modo = modo
	f.emitting = modo > 0
	if modo == 0:
		return
	var D: Dictionary = _p.fa_feixe if modo == 2 else _p.fa_motes
	f.position = D.pos
	if D.has("anel"):
		f.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		f.emission_ring_axis = Vector3.UP
		f.emission_ring_inner_radius = (D.anel as Vector2).x
		f.emission_ring_radius = (D.anel as Vector2).y
		f.emission_ring_height = 0.02
	else:
		f.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		f.emission_box_extents = D.caixa
	f.initial_velocity_min = (D.vel as Vector2).x
	f.initial_velocity_max = (D.vel as Vector2).y

## medalhão: face com o símbolo (dzr_emblema.gdshader) e moldura chanfrada (ouro; prata no hexágono das armas).
## Feito deitado (face para +Y, "cima" do desenho para -Z); quem usa gira.
func _medalhao(r: float, simbolo: int, n_travas: int, hexagono: bool) -> Node3D:
	var key := "med_%d_%d" % [simbolo, int(hexagono)]
	var M: Dictionary = _malhas.get(key, {})
	var lados := 6 if hexagono else 48
	var o := PI / 6.0 if hexagono else 0.0
	if M.is_empty():
		var b := MB.new()
		b.disco(r, lados, o, 0.0)
		M.face = b.malha()
		b = MB.new()
		var ri := r * 0.94
		var ro := r * 1.16
		b.torno(PackedVector2Array([Vector2(ro, -0.012), Vector2(ro, 0.006), Vector2(ro - 0.006, 0.012),
			Vector2(ri + 0.004, 0.012), Vector2(ri, 0.004), Vector2(ri, -0.001)]), lados, not hexagono, o, o + TAU)
		M.moldura = b.malha()
		_malhas[key] = M
	var n := Node3D.new()
	var face := _mat(SH_EMBLEMA, {"simbolo": simbolo, "cor_energia": _cor, "n_travas": float(n_travas),
		"cor_trava": VERMELHO, "tamanho": 0.86 if hexagono else 1.0}, true, false, true)
	var mold := _mat(SH_CASCA, {"cor": PRATA if simbolo == 1 else OURO, "metalico": 0.95, "aspereza": 0.22,
		"escovado": 0.06})
	n.add_child(_mi(M.face, face))
	n.add_child(_mi(M.moldura, mold))
	return n

# ---------------------------------------------------------------- estados

func _set_energia() -> void:
	if not _pronto:
		return
	for m in _m_energia:
		(m as ShaderMaterial).set_shader_parameter("energia", energia)
	if _p.has("m_chao"):
		(_p.m_chao as ShaderMaterial).set_shader_parameter("anel", 0.2 + 0.6 * energia + 0.35 * abrir)
	_faiscas_estado()

func _set_travas() -> void:
	if not _pronto:
		return
	for m in _m_travas:
		(m as ShaderMaterial).set_shader_parameter("travas", travas)
	match cat:
		"armas":
			# os pinos descem para dentro quando todas as travas abrem
			(_p.pinos as Node3D).position.y = PED_H + 0.33 - 0.022 * _suave(0.85, 1.0, travas)
		"veiculos":
			for i in 3:
				var k := _suave(float(i) / 3.0 + 0.05, float(i + 1) / 3.0, travas)
				(_p.fechos[i] as Node3D).rotation.y = deg_to_rad(95.0) * k

func _set_abrir() -> void:
	if not _pronto:
		return
	for m in _m_abrir:
		(m as ShaderMaterial).set_shader_parameter("abrir", abrir)
	var luz := _suave(0.12, 0.6, abrir)
	var cor := _cor.lerp(cor_raridade, _suave(0.04, 0.3, abrir))
	if _p.has("m_chao"):
		(_p.m_chao as ShaderMaterial).set_shader_parameter("anel", 0.2 + 0.6 * energia + 0.35 * abrir)
	if _p.has("feixe"):
		var fx: MeshInstance3D = _p.feixe
		fx.visible = luz > 0.003
		(_p.m_feixe as ShaderMaterial).set_shader_parameter("forca", luz * float(_p.get("feixe_k", 0.85)))
		(_p.m_feixe as ShaderMaterial).set_shader_parameter("cor", cor)
		fx.scale.y = 0.35 + 0.65 * _suave(0.1, 0.8, abrir)
		fx.position.y = float(_p.feixe_y0) + 0.5 * float(_p.feixe_h) * fx.scale.y
	if _p.has("faiscas"):
		_faiscas_estado()
		(_p.m_faiscas as ShaderMaterial).set_shader_parameter("cor", cor.lerp(Color.WHITE, 0.15))
	var ms := _suave(0.42, 0.85, abrir)
	match cat:
		"roupas":
			_tampa_roupas()
			for m in _p.forros:
				(m as ShaderMaterial).set_shader_parameter("brilho", 0.06 + 0.6 * _suave(0.02, 0.4, abrir))
				(m as ShaderMaterial).set_shader_parameter("luz", cor)
			var h: MeshInstance3D = _p.halo
			h.visible = luz > 0.003
			(h.material_override as ShaderMaterial).set_shader_parameter("forca", luz * 0.55)
			(h.material_override as ShaderMaterial).set_shader_parameter("cor", cor)
			_marc.position.y = lerpf(float(_p.boca_y) - 0.16, float(_p.boca_y) + 0.56, _suave(0.4, 1.0, abrir))
			_marc.scale = Vector3.ONE * maxf(ms, 0.001)
			_marc.visible = ms > 0.001
		"armas":
			var ab := _suave(0.0, 0.42, abrir)
			(_p.tampas[0] as Node3D).rotation.z = deg_to_rad(-118.0) * ab
			(_p.tampas[1] as Node3D).rotation.z = deg_to_rad(-118.0) * ab
			var sobe := _suave(0.2, 0.62, abrir)
			var nuc: Node3D = _p.nucleo
			nuc.visible = sobe > 0.001
			nuc.position.y = lerpf(PED_H + 0.26, PED_H + 0.62, sobe)
			nuc.scale = Vector3.ONE * lerpf(0.35, 1.0, sobe)
			var h: MeshInstance3D = _p.halo
			h.visible = sobe > 0.001
			(h.material_override as ShaderMaterial).set_shader_parameter("forca", sobe * (0.3 + 0.4 * energia) * (1.0 - 0.6 * falha))
			# o projetor falhou: o núcleo, os anéis e o brilho em volta ficam vermelhos e fracos (o miolo não fica
			# mais branco) e as faíscas param de subir
			var fcor := _cor.lerp(COR_FALHA, falha)
			(h.material_override as ShaderMaterial).set_shader_parameter("cor", fcor)
			(_p.m_esf as ShaderMaterial).set_shader_parameter("cor", fcor)
			(_p.m_esf as ShaderMaterial).set_shader_parameter("miolo", Color(0.85, 0.97, 1.0).lerp(Color(1.0, 0.4, 0.45), falha))
			(_p.m_esf as ShaderMaterial).set_shader_parameter("brilho", 1.0 - 0.6 * falha)
			(_p.m_anel as ShaderMaterial).set_shader_parameter("cor", fcor)
			(_p.m_anel as ShaderMaterial).set_shader_parameter("miolo", Color(0.85, 0.97, 1.0).lerp(Color(1.0, 0.45, 0.5), falha))
			if falha >= 0.99 and _p.has("faiscas"):
				(_p.faiscas as CPUParticles3D).emitting = false
			var cone_k := _suave(0.5, 0.92, abrir)
			var mc: MeshInstance3D = _p.cone
			mc.visible = cone_k * (1.0 - falha) > 0.003
			mc.scale = Vector3(lerpf(0.4, 1.0, cone_k), maxf(cone_k, 0.01), lerpf(0.4, 1.0, cone_k))
			mc.position.y = PED_H + 0.62 + 0.41 * mc.scale.y
			(_p.m_cone as ShaderMaterial).set_shader_parameter("forca", cone_k * 0.75 * (1.0 - falha))
			(_p.m_cone as ShaderMaterial).set_shader_parameter("cor", _cor.lerp(cor_raridade, _suave(0.7, 1.0, abrir) * 0.85))
			var h2: MeshInstance3D = _p.halo2
			var rv := _suave(0.7, 1.0, abrir) * (1.0 - falha)
			h2.visible = rv > 0.003
			(h2.material_override as ShaderMaterial).set_shader_parameter("forca", rv * 0.5)
			(h2.material_override as ShaderMaterial).set_shader_parameter("cor", cor_raridade)
			_marc.position.y = lerpf(1.05, 1.3, _suave(0.62, 1.0, abrir))
			var mk := _suave(0.62, 0.95, abrir)
			_marc.scale = Vector3.ONE * maxf(mk, 0.001)
			_marc.visible = mk > 0.001
		"veiculos":
			var ab := _suave(0.0, 0.6, abrir)
			(_p.metades[0] as Node3D).rotation.y = deg_to_rad(100.0) * ab
			(_p.metades[1] as Node3D).rotation.y = deg_to_rad(-100.0) * ab
			var sobe := _suave(0.3, 0.9, abrir)
			var plat: Node3D = _p.plataforma
			plat.position.y = lerpf(BASE_H + 0.002, BASE_H + 0.2, sobe)
			var pist: Node3D = _p.pistao
			pist.position.y = BASE_H
			pist.scale = Vector3(1.0, maxf(plat.position.y - BASE_H, 0.002), 1.0)
			var h: MeshInstance3D = _p.halo
			var rv := _suave(0.6, 1.0, abrir)
			h.visible = rv > 0.003
			(h.material_override as ShaderMaterial).set_shader_parameter("forca", rv * 0.45)
			(h.material_override as ShaderMaterial).set_shader_parameter("cor", cor)
			var mk := _suave(0.25, 0.7, abrir)
			_marc.scale = Vector3.ONE * maxf(mk, 0.001)
			_marc.visible = mk > 0.001

static func _suave(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

# ---------------------------------------------------------------- materiais e malhas

## material com os parâmetros P; e/a/t: recebe energia / abrir / travas
func _mat(sh: Shader, P: Dictionary, e := false, a := false, t := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in P:
		m.set_shader_parameter(k, P[k])
	if e or P.has("energia"):
		_m_energia.append(m)
	if a:
		_m_abrir.append(m)
	if t or (P.has("modo") and sh == SH_NEON and int(P.modo) == 1):
		_m_travas.append(m)
	return m

func _mi(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## malha da caixa do jogo (assets/items/caixa/) com um material por superfície
func _mi_res(nome: String, mats: Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = load(CAIXA + nome + ".res")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in mini(mats.size(), mi.mesh.get_surface_count()):
		mi.set_surface_override_material(i, mats[i])
	return mi

## montador de malhas: triângulos com normal por face (ou por vértice), UV e cor do vértice (índice das travas).
## xf: transformação aplicada a tudo o que for feito depois. No Godot a frente do triângulo é no sentido horário:
## tri() e quad() acertam a ordem pela normal pedida.
class MB:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	var cor := Color(0, 0, 0, 1)
	var xf := Transform3D():
		set(t):
			xf = t
			_nb = t.basis.inverse().transposed()
	var _nb := Basis()

	func ponto(p: Vector3, nr: Vector3, t: Vector2) -> int:
		v.append(xf * p)
		n.append((_nb * nr).normalized())
		uv.append(t)
		c.append(cor)
		return v.size() - 1

	func tri(a: Vector3, b: Vector3, d: Vector3, nr: Vector3, ta := Vector2.ZERO, tb := Vector2.ZERO, td := Vector2.ZERO) -> void:
		var i := ponto(a, nr, ta)
		var j := ponto(b, nr, tb)
		var k := ponto(d, nr, td)
		if (b - a).cross(d - a).dot(nr) > 0.0:
			ix.append(i)
			ix.append(k)
			ix.append(j)
		else:
			ix.append(i)
			ix.append(j)
			ix.append(k)

	## quadrilátero a-b-d-e (em volta), normal nr para todos
	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nr: Vector3) -> void:
		tri(a, b, d, nr)
		tri(a, d, e, nr)

	## quadrilátero com normal e UV por vértice (a ordem é acertada pela normal média)
	func quad4(P: Array, N: Array, T: Array) -> void:
		var fn: Vector3 = (N[0] + N[1] + N[2] + N[3]) as Vector3
		var i0 := ponto(P[0], N[0], T[0])
		var i1 := ponto(P[1], N[1], T[1])
		var i2 := ponto(P[2], N[2], T[2])
		var i3 := ponto(P[3], N[3], T[3])
		var d1: Vector3 = (P[1] as Vector3) - (P[0] as Vector3)
		var d2: Vector3 = (P[2] as Vector3) - (P[0] as Vector3)
		var d3: Vector3 = (P[3] as Vector3) - (P[0] as Vector3)
		var cr := d1.cross(d2)
		if cr.length_squared() < 1e-14:
			cr = d2.cross(d3)
		if cr.dot(fn) > 0.0:
			ix.append_array(PackedInt32Array([i0, i2, i1, i0, i3, i2]))
		else:
			ix.append_array(PackedInt32Array([i0, i1, i2, i0, i2, i3]))

	## caixa com as arestas chanfradas (c), centrada em ct
	func caixa(sz: Vector3, ch: float, ct := Vector3.ZERO) -> void:
		var h := sz * 0.5
		ch = minf(ch, minf(h.x, minf(h.y, h.z)) * 0.95)
		for ax in 3:
			var u := (ax + 1) % 3
			var w := (ax + 2) % 3
			for s in [-1.0, 1.0]:
				var nr := Vector3.ZERO
				nr[ax] = s
				var q := []
				for pp in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var p := Vector3.ZERO
					p[ax] = h[ax] * s
					p[u] = (h[u] - ch) * pp.x
					p[w] = (h[w] - ch) * pp.y
					q.append(ct + p)
				quad(q[0], q[1], q[2], q[3], nr)
		if ch <= 0.0:
			return
		for ax in 3:
			var u := (ax + 1) % 3
			var w := (ax + 2) % 3
			for su in [-1.0, 1.0]:
				for sw in [-1.0, 1.0]:
					var nr := Vector3.ZERO
					nr[u] = su
					nr[w] = sw
					nr = nr.normalized()
					var q := []
					for sa in [-1.0, 1.0]:
						var p1 := Vector3.ZERO
						p1[ax] = (h[ax] - ch) * sa
						p1[u] = h[u] * su
						p1[w] = (h[w] - ch) * sw
						var p2 := Vector3.ZERO
						p2[ax] = (h[ax] - ch) * sa
						p2[u] = (h[u] - ch) * su
						p2[w] = h[w] * sw
						q.append([ct + p1, ct + p2])
					quad(q[0][0], q[1][0], q[1][1], q[0][1], nr)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz2 in [-1.0, 1.0]:
					var a := ct + Vector3(h.x * sx, (h.y - ch) * sy, (h.z - ch) * sz2)
					var b := ct + Vector3((h.x - ch) * sx, h.y * sy, (h.z - ch) * sz2)
					var d := ct + Vector3((h.x - ch) * sx, (h.y - ch) * sy, h.z * sz2)
					tri(a, b, d, Vector3(sx, sy, sz2).normalized())

	## sólido de revolução em volta do eixo Y. perfil: pontos (raio, altura), percorridos com o material à esquerda
	## (a frente da superfície fica à direita do sentido do perfil: de baixo para cima por fora = para fora).
	## lados: segmentos na volta inteira; a0..a1: só um pedaço da volta (ângulo 0 = +Z, crescendo para +X).
	## liso: normais lisas em volta (false = facetado, para octógonos e hexágonos). As quinas do perfil com menos de
	## 35 graus ficam lisas (domos), as outras ficam vivas. dentro: vira a frente para o outro lado.
	func torno(perfil: PackedVector2Array, lados: int, liso := true, a0 := 0.0, a1 := TAU, dentro := false) -> void:
		var ns := maxi(1, int(ceil(lados * absf(a1 - a0) / TAU - 0.001)))
		var sg := -1.0 if dentro else 1.0
		var np := perfil.size()
		var sn := []
		var comp := [0.0]
		for i in np - 1:
			var t := perfil[i + 1] - perfil[i]
			sn.append(Vector2(t.y, -t.x).normalized() * sg)
			comp.append(float(comp[i]) + t.length())
		var total := maxf(float(comp[np - 1]), 1e-6)
		for i in np - 1:
			var s0: Vector2 = sn[i]
			var s1: Vector2 = sn[i]
			if i > 0 and (sn[i - 1] as Vector2).dot(sn[i]) > 0.82:
				s0 = ((sn[i - 1] as Vector2) + (sn[i] as Vector2)).normalized()
			if i < np - 2 and (sn[i + 1] as Vector2).dot(sn[i]) > 0.82:
				s1 = ((sn[i + 1] as Vector2) + (sn[i] as Vector2)).normalized()
			var p0 := perfil[i]
			var p1 := perfil[i + 1]
			if (p1 - p0).length_squared() < 1e-12:
				continue
			for j in ns:
				var ta := lerpf(a0, a1, float(j) / ns)
				var tb := lerpf(a0, a1, float(j + 1) / ns)
				var na := ta
				var nb := tb
				if not liso:
					na = (ta + tb) * 0.5
					nb = na
				var P := [Vector3(p0.x * sin(ta), p0.y, p0.x * cos(ta)), Vector3(p0.x * sin(tb), p0.y, p0.x * cos(tb)),
					Vector3(p1.x * sin(tb), p1.y, p1.x * cos(tb)), Vector3(p1.x * sin(ta), p1.y, p1.x * cos(ta))]
				var N := [Vector3(s0.x * sin(na), s0.y, s0.x * cos(na)), Vector3(s0.x * sin(nb), s0.y, s0.x * cos(nb)),
					Vector3(s1.x * sin(nb), s1.y, s1.x * cos(nb)), Vector3(s1.x * sin(na), s1.y, s1.x * cos(na))]
				var u0 := float(j) / ns
				var u1 := float(j + 1) / ns
				var v0 := float(comp[i]) / total
				var v1 := float(comp[i + 1]) / total
				var T := [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]
				quad4(P, N, T)

	## disco deitado (face para +Y) de raio r com UV plano (0 a 1 no diâmetro; -Z = V menor)
	func disco(r: float, lados: int, a0: float, y: float) -> void:
		var ct := Vector3(0.0, y, 0.0)
		for j in lados:
			var ta := a0 + TAU * j / lados
			var tb := a0 + TAU * (j + 1) / lados
			var A := Vector3(r * sin(ta), y, r * cos(ta))
			var B := Vector3(r * sin(tb), y, r * cos(tb))
			var i := ponto(ct, Vector3.UP, Vector2(0.5, 0.5))
			var ia := ponto(A, Vector3.UP, Vector2(0.5 + A.x / (2.0 * r), 0.5 + A.z / (2.0 * r)))
			var ib := ponto(B, Vector3.UP, Vector2(0.5 + B.x / (2.0 * r), 0.5 + B.z / (2.0 * r)))
			if (A - ct).cross(B - ct).dot(Vector3.UP) > 0.0:
				ix.append_array(PackedInt32Array([i, ib, ia]))
			else:
				ix.append_array(PackedInt32Array([i, ia, ib]))

	func arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = ix
		return a

	func malha() -> ArrayMesh:
		var m := ArrayMesh.new()
		if v.size() > 0:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
		return m
