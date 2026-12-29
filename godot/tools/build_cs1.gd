## CONTRA SQUAD — mapa próprio e fechado ("cs1") feito com o kit do Deserto Rubro (tools/deserto/kit.gd, obras.gd,
## objetos.gd) no formato que o jogo já lê (scripts/map.gd: blocos de 256 m). 4 blocos em volta da origem: área de jogo
## do layout ("borda": polígono; sem ele, quadrado de "meio" + 4), muro de borda com parede invisível alta atrás,
## talude e silhuetas até 256 m e um anel de serras (nó "horizonte", no bloco 0_0) até ~3,6 km. Sem loot, veículos,
## cactos nem água.
## A pasta res://map_cs1/ VAI NO APK: não aponta para nada de res://map_deserto/ nem de res://map/ (os dois são pacotes
## baixados: scripts/conteudo.gd MAPA_PASTAS) e não pode entrar no MAPA_PASTAS.
## uso (de dentro da pasta godot/):
##   godot --headless --path . -s res://tools/build_cs1.gd -- prep    (Texture2DArray, shaders, .import, materiais, chao.png)
##   godot --headless --path . --import
##   godot --headless --path . -s res://tools/build_cs1.gd             (blocos e dados)
## O desenho vem de res://tools/cs1/dados/layout.json (pasta com .gdignore; sem o arquivo usa o EXEMPLO daqui).
## Mudou o desenho: rodar os 3 passos de novo (o chao.png dos passos sai do prep).
extends SceneTree

const KIT = preload("res://tools/deserto/kit.gd")
const OBJ = preload("res://tools/deserto/objetos.gd")    # (ou tools/cs1/obras_cs.gd, que estende este)
const CAM := "res://tools/deserto/dados/camadas/"        # camadas soltas do texturas.py (pasta com .gdignore)
const SRC_SH := "res://map_deserto/shaders/"              # só LIDOS na preparação (copiados com os caminhos trocados)
const SRC_TEX := "res://map_deserto/tex/"
const LAYOUT := "res://tools/cs1/dados/layout.json"
const OUT := "res://map_cs1/"
const TILE := 256.0
const EXT := 256.0          # o chão vai de -EXT a EXT (blocos -1 e 0 nos dois eixos)
const S := 4.0              # passo da grade do terreno
const Y0 := 20.0            # chão da área de jogo (y < 0 = água para o jogo: swim.gd, steps.gd; o Deserto fica acima de 19,7)
var MEIO := 100.0           # meia largura da área de jogo (o layout.json pode trocar: "meio")
var MURO := 104.0           # linha do muro da borda (MEIO + 4)
var PLANO := 110.0          # até aqui o chão é plano (os prédios assentam em Y0) (MEIO + 10)
var BORDA := PackedVector2Array()   # linha do muro da borda (polígono do layout "borda", ou o quadrado de MURO)
const TALUDE := 12.0        # quanto o chão sobe do PLANO até a beira (EXT)
const LOD_MIN := 3000
const BARREIRA := 40.0      # altura da parede invisível atrás do muro (acima de Y0)
## anel de serras: [escala do quadrado da beira, altura acima de Y0, ondulação (m), quanto vira círculo]
const ANEIS := [[1.0, 0.0, 0.0, 0.0], [1.3, 18.0, 4.0, 0.25], [2.2, 34.0, 10.0, 0.6], [4.0, 46.0, 16.0, 1.0],
	[8.0, 26.0, 10.0, 1.0], [14.0, 0.0, 0.0, 1.0]]

## exemplo pequeno (só para o script rodar sem layout.json). Campos: ver a receita, seção 3.
const EXEMPLO := {
	"predios": [
		{"id": 1, "tipo": "casa", "x": -60.0, "z": -55.0, "k": 0, "w": 11.0, "d": 9.0, "n": 1, "est": "reboco", "seed": 11, "escada_fora": 1},
		{"id": 2, "tipo": "sobrado", "x": 55.0, "z": 50.0, "k": 2, "w": 12.0, "d": 10.0, "n": 2, "est": "tijolo", "seed": 12},
		{"id": 3, "tipo": "armazem", "x": 0.0, "z": 0.0, "k": 1, "w": 20.0, "d": 14.0, "n": 1, "est": "metal", "seed": 13},
		{"id": 4, "tipo": "loja", "x": -55.0, "z": 45.0, "k": 1, "w": 12.0, "d": 10.0, "n": 1, "est": "reboco", "seed": 14, "varanda": 2.6},
		{"id": 5, "tipo": "escritorio", "x": 50.0, "z": -50.0, "k": 3, "w": 14.0, "d": 10.0, "n": 2, "est": "concreto", "seed": 15}
	],
	"objetos": [
		["conteiner", 20.0, -25.0, 0.0, 1.0], ["conteiner", 23.0, -25.0, 0.0, 1.0], ["conteiner", 21.5, -25.0, 0.0, 1.0, 1],
		["sacos", -20.0, 20.0, 0.3, 1.0], ["sacos", 25.0, 30.0, -0.5, 1.0],
		["carro_velho", -30.0, -10.0, 0.4, 1.0], ["carro_velho", 35.0, 5.0, 1.9, 1.0],
		["piso_obs", 0.0, -78.0, 0.0, 1.0, 150.0, 9.0, "asfalto"]
	],
	"muros": [[-30.0, 70.0, 10.0, 70.0, 1.6, "bloco"]],
	"terra": [[-100.0, -100.0, 100.0, 100.0]],
	"fora": [["caixa_agua", 150.0, -60.0, 0.0, 1.4], ["silo", -170.0, 120.0, 0.0, 1.2], ["torre_radio", 160.0, 170.0, 0.0, 1.0]],
	"cascas": [[140.0, 40.0, 24.0, 14.0, 13.0, 0.1, "concreto"], [-150.0, -30.0, 18.0, 12.0, 10.0, -0.2, "reboco"],
		[-40.0, 160.0, 30.0, 16.0, 16.0, 0.0, "bloco"], [30.0, -150.0, 22.0, 12.0, 9.6, 0.3, "tijolo"]],
	"pads": [[[-80.0, -80.0], [80.0, 80.0]], [[-80.0, 80.0], [80.0, -80.0]]],
	"gas_r0": 95.0
}

var L: Dictionary = {}
var K
var ob
var m_pred: Material
var m_rec: Material
var m_terr: Material
var NG := 0
var HG := PackedFloat32Array()
var hz                      # Bloco do kit só com as serras do horizonte
var _chao := PackedByteArray()   # chao.png (1 byte por pixel)

func _init() -> void:
	_carrega_layout()
	if OS.get_cmdline_user_args().has("prep"):
		_prep()
	else:
		_monta()
	quit()

func _carrega_layout() -> void:
	if FileAccess.file_exists(LAYOUT):
		L = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	else:
		L = EXEMPLO.duplicate(true)
	for k in ["predios", "objetos", "muros", "terra", "fora", "cascas", "pads"]:
		if not L.has(k):
			L[k] = []
	MEIO = clampf(float(L.get("meio", 100.0)), 40.0, 200.0)
	MURO = MEIO + 4.0
	PLANO = MEIO + 10.0
	BORDA = PackedVector2Array()
	if L.get("borda", []).size() >= 3:
		# polígono da borda (sentido horário visto de cima, x para a direita e z para baixo): o muro anda por ele
		MURO = 0.0
		for v in L.borda:
			BORDA.append(Vector2(float(v[0]), float(v[1])))
			MURO = maxf(MURO, maxf(absf(float(v[0])), absf(float(v[1]))))
		PLANO = maxf(PLANO, MURO + 6.0)
	else:
		BORDA = PackedVector2Array([Vector2(-MURO, -MURO), Vector2(MURO, -MURO), Vector2(MURO, MURO), Vector2(-MURO, MURO)])
	_grade()

## dentro da área de jogo (dentro do polígono do muro)
func dentro(x: float, z: float) -> bool:
	return Geometry2D.is_point_in_polygon(Vector2(x, z), BORDA)

# ================================================================ preparação (texturas, shaders, materiais, chão)
func _prep() -> void:
	for p in ["mats", "tiles", "tex", "shaders"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + p))
	# 1) Texture2DArray dos prédios: as mesmas 39 camadas do Deserto, na ordem do kit.gd CAMADA (nome em ordem alfabética)
	var lista: Array = []
	for f in DirAccess.get_files_at(CAM):
		if f.ends_with(".png"):
			lista.append(f)
	lista.sort()
	assert(lista.size() == 39, "camadas: esperava 39 (texturas.py CAMADAS + RECORTE)")
	var big := Image.create(512, 512 * lista.size(), false, Image.FORMAT_RGBA8)
	for i in lista.size():
		var im := Image.load_from_file(ProjectSettings.globalize_path(CAM + String(lista[i])))
		im.convert(Image.FORMAT_RGBA8)
		if im.get_width() != 512 or im.get_height() != 512:
			im.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		big.blit_rect(im, Rect2i(0, 0, 512, 512), Vector2i(0, i * 512))
	big.save_png(ProjectSettings.globalize_path(OUT + "tex/predios_array.png"))
	_imp_array(OUT + "tex/predios_array.png", lista.size())
	# 2) chão: só 3 texturas (seco, rocha, terra batida); areia e barro ficam com peso 0 e apontam para a do chão seco
	for f in ["chao_seco", "chao_rocha", "chao_terra", "porta", "chao_camadas"]:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SRC_TEX + f + ".png"), ProjectSettings.globalize_path(OUT + "tex/" + f + ".png"))
		_imp_tex(OUT + "tex/" + f + ".png", f != "chao_camadas")
	# 3) shaders: cópia com o #include trocado (nada de res://map_deserto/ no mapa novo). Sem copiar os .uid.
	for f in ["predios.gdshaderinc", "predios.gdshader", "predios_recorte.gdshader", "terreno.gdshader"]:
		_texto(OUT + "shaders/" + f, FileAccess.get_file_as_string(SRC_SH + f).replace(SRC_SH, OUT + "shaders/"))
	# 4) materiais (texto, por caminho, como o build_deserto.gd)
	var sh := OUT + "shaders/"
	var tx := OUT + "tex/"
	_tres(OUT + "mats/predios.tres", "ShaderMaterial", [["Shader", sh + "predios.gdshader"], ["CompressedTexture2DArray", tx + "predios_array.png"]],
		"shader = ExtResource(\"1\")\nshader_parameter/tex = ExtResource(\"2\")\n")
	_tres(OUT + "mats/recorte.tres", "ShaderMaterial", [["Shader", sh + "predios_recorte.gdshader"], ["CompressedTexture2DArray", tx + "predios_array.png"]],
		"shader = ExtResource(\"1\")\nshader_parameter/tex = ExtResource(\"2\")\n")
	_tres(OUT + "mats/terreno.tres", "ShaderMaterial", [["Shader", sh + "terreno.gdshader"], ["Texture2D", tx + "chao_seco.png"],
		["Texture2D", tx + "chao_rocha.png"], ["Texture2D", tx + "chao_terra.png"], ["Texture2D", tx + "chao_camadas.png"]],
		"shader = ExtResource(\"1\")\nshader_parameter/t_seco = ExtResource(\"2\")\nshader_parameter/t_areia = ExtResource(\"2\")\n"
		+ "shader_parameter/t_rocha = ExtResource(\"3\")\nshader_parameter/t_barro = ExtResource(\"2\")\n"
		+ "shader_parameter/t_terra = ExtResource(\"4\")\nshader_parameter/t_camadas = ExtResource(\"5\")\n")
	_tres(OUT + "mats/porta.tres", "StandardMaterial3D", [["Texture2D", tx + "porta.png"]],
		"albedo_color = Color(1, 1, 1, 1)\nalbedo_texture = ExtResource(\"1\")\nroughness = 0.65\ntexture_filter = 5\n")
	_tres(OUT + "mats/macaneta.tres", "StandardMaterial3D", [], "albedo_color = Color(0.788235, 0.698039, 0.478431, 1)\nmetallic = 0.8\nroughness = 0.3\n")
	_tres(OUT + "mats/vidro.tres", "StandardMaterial3D", [], "transparency = 1\ncull_mode = 2\nalbedo_color = Color(0.56, 0.7, 0.76, 0.42)\nmetallic = 0.2\nroughness = 0.05\n")
	_tres(OUT + "mats/vidro2.tres", "StandardMaterial3D", [], "transparency = 1\ncull_mode = 2\nalbedo_color = Color(0.75, 0.84, 0.88, 0.2)\nmetallic = 0.2\nroughness = 0.05\n")
	# 5) chão dos passos (scripts/steps.gd): 1 pixel = 2 m, de -EXT a EXT; importado como Image
	_chao_png()
	print("PREP OK: agora godot --headless --path . --import")

## chao.png: (código do chão & 15) | (andar de cima << 4), as regras de tools/deserto/chao.py
## 1/2 duro, 3 piso, 4 madeira, 5 metal, 9 terra, 10 cascalho, 13 fora da área de jogo
func _chao_png() -> void:
	var M := int(2.0 * EXT / 2.0)
	_chao.resize(M * M)
	for pz in M:
		for px in M:
			var x := -EXT + (px + 0.5) * 2.0
			var z := -EXT + (pz + 0.5) * 2.0
			_chao[pz * M + px] = 9 if dentro(x, z) else 13
	for o in L.objetos:
		if String(o[0]) == "piso_obs":
			var w2 := float(o[5]) if o.size() > 5 else 20.0
			var d2 := float(o[6]) if o.size() > 6 else 10.0
			var g := 2 if o.size() > 7 and String(o[7]) == "calcada" else 1
			_pinta(M, Vector2(float(o[1]), float(o[2])), float(o[3]), w2, d2, g)
	for p in L.predios:
		var tp := String(p.tipo)
		if tp == "ruina":
			continue                       # ruína: sem piso
		var g := 2 if tp in ["plataforma", "posto_cobertura"] else int({"metal": 5, "madeira": 4}.get(String(p.est), 3))
		var cima := g if g != 2 else 0
		_pinta(M, Vector2(float(p.x), float(p.z)), int(p.k) * PI * 0.5, float(p.w), float(p.d), (g & 15) | (cima << 4))
	var img := Image.create_from_data(M, M, false, Image.FORMAT_L8, _chao)   # bytes exatos (set_pixel passa pela cor)
	img.save_png(ProjectSettings.globalize_path(OUT + "chao.png"))
	_texto(OUT + "chao.png.import", "[remap]\n\nimporter=\"image\"\ntype=\"Image\"\n\n[params]\n\n")

## retângulo girado (giro = o mesmo do Basis(UP, giro) dos prédios e objetos) pintado com o valor v em _chao
func _pinta(M: int, c: Vector2, rot: float, w2: float, d2: float, v: int) -> void:
	var r := Vector2(w2, d2).length() * 0.5
	var i0 := maxi(0, int((c.x - r + EXT) / 2.0))
	var i1 := mini(M - 1, int((c.x + r + EXT) / 2.0))
	var j0 := maxi(0, int((c.y - r + EXT) / 2.0))
	var j1 := mini(M - 1, int((c.y + r + EXT) / 2.0))
	var cs := cos(rot)
	var sn := sin(rot)
	for pz in range(j0, j1 + 1):
		for px in range(i0, i1 + 1):
			var dx := -EXT + (px + 0.5) * 2.0 - c.x
			var dz := -EXT + (pz + 0.5) * 2.0 - c.y
			if absf(dx * cs - dz * sn) <= w2 * 0.5 and absf(dx * sn + dz * cs) <= d2 * 0.5:
				_chao[pz * M + px] = v

func _tres(path: String, tipo: String, ext: Array, props: String) -> void:
	var s := "[gd_resource type=\"%s\" load_steps=%d format=3]\n\n" % [tipo, ext.size() + 1]
	for i in ext.size():
		s += "[ext_resource type=\"%s\" path=\"%s\" id=\"%d\"]\n" % [ext[i][0], ext[i][1], i + 1]
	if not ext.is_empty():
		s += "\n"
	_texto(path, s + "[resource]\n" + props)

func _imp_tex(path: String, vram: bool) -> void:
	var s := "[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[params]\n\n"
	s += "compress/mode=%d\n" % (2 if vram else 0)
	s += "compress/high_quality=false\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\n"
	s += "compress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\n"
	s += "mipmaps/generate=%s\nmipmaps/limit=-1\n" % ("true" if vram else "false")
	s += "roughness/mode=0\nroughness/src_normal=\"\"\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\n"
	s += "process/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\n"
	s += "process/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\n"
	s += "detect_3d/compress_to=%d\n" % (1 if vram else 0)
	_texto(path + ".import", s)

func _imp_array(path: String, n: int) -> void:
	var s := "[remap]\n\nimporter=\"2d_array_texture\"\ntype=\"CompressedTexture2DArray\"\n\n[params]\n\n"
	s += "compress/mode=2\ncompress/high_quality=false\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\n"
	s += "compress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/channel_pack=0\nmipmaps/generate=true\n"
	s += "mipmaps/limit=-1\nslices/horizontal=1\nslices/vertical=%d\n" % n
	_texto(path + ".import", s)

func _texto(path: String, s: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(s)
	f.close()

# ================================================================ chão (alturas)
func _subida(x: float, z: float) -> float:
	var r := pow(pow(absf(x), 8.0) + pow(absf(z), 8.0), 0.125)      # "raio" de quadrado com cantos redondos
	return clampf((r - PLANO) / (EXT - PLANO), 0.0, 1.0)

func _grade() -> void:
	NG = int(round(2.0 * EXT / S)) + 1
	HG.resize(NG * NG)
	for j in NG:
		for i in NG:
			var x := -EXT + i * S
			var z := -EXT + j * S
			var t := _subida(x, z)
			var ond := sin(x * 0.045 + z * 0.021) * 0.5 + sin(z * 0.058 - x * 0.033) * 0.5
			HG[j * NG + i] = Y0 + t * t * (3.0 - 2.0 * t) * TALUDE + t * ond * 2.0

func hg(i: int, j: int) -> float:
	return HG[clampi(j, 0, NG - 1) * NG + clampi(i, 0, NG - 1)]

## altura do chão em (x, z), igual aos triângulos da malha do terreno (cópia de build_deserto.gd altura())
func altura(x: float, z: float) -> float:
	var fx := (x + EXT) / S
	var fz := (z + EXT) / S
	var i := clampi(floori(fx), 0, NG - 2)
	var j := clampi(floori(fz), 0, NG - 2)
	var u := clampf(fx - i, 0.0, 1.0)
	var v := clampf(fz - j, 0.0, 1.0)
	var h00 := hg(i, j)
	var h10 := hg(i + 1, j)
	var h01 := hg(i, j + 1)
	var h11 := hg(i + 1, j + 1)
	if u + v <= 1.0:
		return h00 + (h10 - h00) * u + (h01 - h00) * v
	return h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)

## terra batida (UV2.x do terreno): retângulos [x0, z0, x1, z1] do layout com 3 m de borda macia
func _terra(x: float, z: float) -> float:
	var v := 0.0
	for r in L.terra:
		var dx := maxf(maxf(float(r[0]) - x, x - float(r[2])), 0.0)
		var dz := maxf(maxf(float(r[1]) - z, z - float(r[3])), 0.0)
		v = maxf(v, 1.0 - clampf(Vector2(dx, dz).length() / 3.0, 0.0, 1.0))
	return v

## beira do chão (quadrado de -EXT a EXT, passo S), na ordem de tools/deserto/chao.py (borda.json)
func _beira() -> Array:
	var out := []
	var lado := int(round(2.0 * EXT / S))
	for i in lado:
		out.append(Vector2(-EXT + i * S, -EXT))
	for i in lado:
		out.append(Vector2(EXT, -EXT + i * S))
	for i in lado:
		out.append(Vector2(EXT - i * S, EXT))
	for i in lado:
		out.append(Vector2(-EXT, EXT - i * S))
	return out

# ================================================================ montagem
func _monta() -> void:
	var t0 := Time.get_ticks_msec()
	m_pred = load(OUT + "mats/predios.tres")
	m_rec = load(OUT + "mats/recorte.tres")
	m_terr = load(OUT + "mats/terreno.tres")
	assert(m_pred != null and m_rec != null and m_terr != null, "rode antes: -- prep e depois --import")
	K = KIT.new()
	K._m("morro", "branco", 1.0, 0.0, Color(1, 1, 1), Vector2(1, 1))     # serras do horizonte (só a cor do vértice)
	ob = OBJ.new()
	ob.alt = altura
	# prédios: as malhas de dentro de cada um num nó só dele ("dentro_p<id>/interior")
	for pb in L.predios:
		var p: Dictionary = (pb as Dictionary).duplicate()
		p.y = Y0 + 0.35            # alicerce (tools/deserto/lugares.py aplainar)
		p.y_chao = Y0
		K.cel_fixo = "p%d" % int(p.id)
		ob.predio(K, p)
	K.cel_fixo = ""
	print("predios ", (Time.get_ticks_msec() - t0) / 1000.0, " s ", ob.conta)
	for o in L.objetos + L.fora:
		_objeto(o)
	for m in L.muros:
		_muro(Vector2(float(m[0]), float(m[1])), Vector2(float(m[2]), float(m[3])), float(m[4]), String(m[5]) if m.size() > 5 else "concreto")
	_borda()
	for c in L.cascas:
		_casca(c)
	K.fecha_vidros()
	_horizonte()
	var nomes: Array = []
	for tz in [-1, 0]:
		for tx in [-1, 0]:
			var k := _bloco(tx, tz)
			if k != "":
				nomes.append(k)
	_texto(OUT + "tiles.json", JSON.stringify(nomes))
	_dados()
	print("PRONTO ", nomes, " em ", (Time.get_ticks_msec() - t0) / 1000.0, " s; objetos ", ob.conta_obj)

## objeto do kit ([tipo, x, z, giro, escala, ...]); contêiner com o[5] = andar da pilha (1 = em cima de um)
func _objeto(o: Array) -> void:
	var nivel := int(o[5]) if String(o[0]) == "conteiner" and o.size() > 5 else 0
	if nivel > 0:
		ob.alt = func(x: float, z: float) -> float: return altura(x, z) + 2.59 * nivel
	# caixa d'água com "vao" no fim: o tanque deitado do layout passa por baixo dela (sem as travessas de baixo nos lados x)
	ob.caixa_vao = String(o[0]) == "caixa_agua" and o.size() > 5 and String(o[5]) == "vao"
	ob.objeto(K, o)
	ob.caixa_vao = false
	ob.alt = altura

## muro reto de a até b (x, z do mundo) em pedaços de 4 m (modelo: objetos.gd muro_base): h acima do chão, capa e colisão
func _muro(a: Vector2, b: Vector2, h: float, mat := "concreto", cor := Color(0.86, 0.84, 0.78), esp := 0.3) -> void:
	var comp := a.distance_to(b)
	if comp < 0.1:
		return
	var dir := (b - a) / comp
	var ang := atan2(-dir.y, dir.x)
	var t := 0.0
	while t < comp - 0.01:
		var t1 := minf(t + 4.0, comp)
		var p0 := a + dir * t
		var p1 := a + dir * t1
		var cen := (p0 + p1) * 0.5
		K.sel(Vector3(cen.x, 0, cen.y))
		K.alvo = "pred"
		K.tinta = Color.WHITE
		var h0 := altura(p0.x, p0.y)
		var h1 := altura(p1.x, p1.y)
		var hb := minf(h0, h1) - 0.6
		var ht := maxf(h0, h1) + h
		var xf := Transform3D(Basis(Vector3.UP, ang), Vector3(cen.x, (hb + ht) * 0.5, cen.y))
		var sz := Vector3(t1 - t + 0.02, ht - hb, esp)
		K.caixa(mat, xf, sz, cor, {"skip": 32})
		K.col(xf, sz)
		var xf2 := Transform3D(Basis(Vector3.UP, ang), Vector3(cen.x, ht + 0.06, cen.y))
		K.caixa("concreto", xf2, Vector3(t1 - t + 0.02, 0.12, esp + 0.12), Color(0.92, 0.9, 0.86), {"skip": 32})
		t = t1

## borda da área de jogo: muro de 5 m na linha do polígono BORDA e, 0,6 m para fora, uma parede invisível de BARREIRA
## de altura. Canto convexo (para fora): as duas paredes invisíveis passam do canto e se cruzam lá fora; canto côncavo
## (a cruz entrando): elas param antes, para não entrar na área de jogo do outro lado do canto.
func _borda() -> void:
	var q := BORDA
	var n := q.size()
	for i in n:
		var a: Vector2 = q[i]
		var b: Vector2 = q[(i + 1) % n]
		var dir := (b - a).normalized()
		_muro(a - dir * 0.15, b + dir * 0.15, 5.0, "concreto")      # 0,15 a mais: fecha a quina do muro
		var fora := Vector2(dir.y, -dir.x)           # normal para fora (sentido horário com z para baixo)
		var d0 := (a - q[(i - 1 + n) % n]).normalized()             # lado que chega no canto a
		var d1 := (q[(i + 2) % n] - b).normalized()                 # lado que sai do canto b
		var ea := 0.9 if d0.x * dir.y - d0.y * dir.x > 0.0 else -0.3
		var eb := 0.9 if dir.x * d1.y - dir.y * d1.x > 0.0 else -0.3
		var pa := a - dir * ea
		var pb := b + dir * eb
		var c := (pa + pb) * 0.5 + fora * 0.6
		K.sel(Vector3(c.x, 0, c.y))
		var ang := atan2(-dir.y, dir.x)
		K.col(Transform3D(Basis(Vector3.UP, ang), Vector3(c.x, Y0 + BARREIRA * 0.5 - 2.0, c.y)), Vector3(pa.distance_to(pb), BARREIRA + 4.0, 0.6))

## prédio de fundo (fora do muro): só a casca e janelas escuras falsas (sem porta, vidro, escada nem colisão)
## c = [x, z, largura, fundo, altura, giro, material]
func _casca(c: Array) -> void:
	var p := Vector2(float(c[0]), float(c[1]))
	var w2 := float(c[2])
	var d2 := float(c[3])
	var h := float(c[4])
	var rot := float(c[5])
	var mat := String(c[6]) if c.size() > 6 else "concreto"
	K.sel(Vector3(p.x, 0, p.y))
	K.alvo = "pred"
	K.tinta = Color.WHITE
	var y := altura(p.x, p.y) - 1.0
	var B := Basis(Vector3.UP, rot)
	K.caixa([mat, mat, mat, mat, "concreto", ""], Transform3D(B, Vector3(p.x, y + (h + 1.0) * 0.5, p.y)), Vector3(w2, h + 1.0, d2), Color(0.9, 0.88, 0.84))
	var cj := Color(0.16, 0.19, 0.22)
	for f in int(h / 3.2):
		var yj := y + 1.0 + f * 3.2 + 1.7
		for lado in 4:
			var comp := w2 if lado < 2 else d2
			var nj := int((comp - 1.0) / 3.0)
			for j in nj:
				var u := -comp * 0.5 + (comp - (nj - 1) * 3.0) * 0.5 + j * 3.0
				var lp := Vector3(u, 0, d2 * 0.5 + 0.03)
				var sz := Vector3(1.3, 1.4, 0.06)
				if lado == 1:
					lp = Vector3(u, 0, -d2 * 0.5 - 0.03)
				elif lado == 2:
					lp = Vector3(w2 * 0.5 + 0.03, 0, u)
					sz = Vector3(0.06, 1.4, 1.3)
				elif lado == 3:
					lp = Vector3(-w2 * 0.5 - 0.03, 0, u)
					sz = Vector3(0.06, 1.4, 1.3)
				K.caixa("pintura", Transform3D(B, Vector3(p.x, yj, p.y) + B * lp), sz, cj, {"skip": 32})

## serras do horizonte: anéis a partir da beira do chão (sem fresta) até ~3,6 km; malha própria (nó "horizonte")
func _horizonte() -> void:
	var base := _beira()
	var n := base.size()
	var R: Array = []
	var Cs: Array = []
	for r in ANEIS.size():
		var ring := PackedVector3Array()
		var cols := PackedColorArray()
		for i in n:
			var p: Vector2 = base[i]
			var q := p
			var y := altura(p.x, p.y) - 0.3            # o 1º anel fica embaixo da beira do chão
			if r > 0:
				var u := p / EXT
				u = u.lerp(u.normalized() * 1.12, float(ANEIS[r][3]))
				q = u * EXT * float(ANEIS[r][0])
				var a := atan2(q.y, q.x)
				y = Y0 + float(ANEIS[r][1]) + float(ANEIS[r][2]) * (0.6 * sin(a * 5.0 + r * 1.7) + 0.4 * sin(a * 11.0 + r * 0.6))
			ring.append(Vector3(q.x, y, q.y))
			cols.append(Color(0.74, 0.62, 0.47).lerp(Color(0.58, 0.45, 0.35), clampf((y - Y0 - 10.0) / 30.0, 0.0, 1.0)))
		R.append(ring)
		Cs.append(cols)
	var N: Array = []
	for r in R.size():
		var nr := PackedVector3Array()
		for i in n:
			var t1: Vector3 = R[r][(i + 1) % n] - R[r][(i - 1 + n) % n]
			var t2: Vector3 = R[mini(r + 1, R.size() - 1)][i] - R[maxi(r - 1, 0)][i]
			var nn := t1.cross(t2).normalized()
			if nn.y < 0.0:
				nn = -nn
			nr.append(nn)
		N.append(nr)
	hz = KIT.Bloco.new()
	K.cur = hz
	K.alvo = "pred"
	K.tinta = Color.WHITE
	var z2 := Vector2.ZERO
	for r in R.size() - 1:
		for i in n:
			var k := (i + 1) % n
			K.quad_nc("morro", [R[r][i], R[r + 1][i], R[r + 1][k], R[r][k]], [N[r][i], N[r + 1][i], N[r + 1][k], N[r][k]],
				[z2, z2, z2, z2], [Cs[r][i], Cs[r + 1][i], Cs[r + 1][k], Cs[r][k]])
	print("horizonte ", hz.pred.i.size() / 3, " triângulos")

# ================================================================ blocos (cópia enxuta de build_deserto.gd)
func _terreno(tx: int, tz: int, C: Vector3) -> MeshInstance3D:
	var nq := int(TILE / S)
	var i0 := clampi(roundi((tx * TILE + EXT) / S), 0, NG - 1)
	var j0 := clampi(roundi((tz * TILE + EXT) / S), 0, NG - 1)
	var i1 := mini(i0 + nq, NG - 1)
	var j1 := mini(j0 + nq, NG - 1)
	if i1 <= i0 or j1 <= j0:
		return null
	var w := i1 - i0 + 1
	var d := j1 - j0 + 1
	var verts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var cols := PackedColorArray()
	var uv2 := PackedVector2Array()
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var x := -EXT + i * S
			var z := -EXT + j * S
			verts.append(Vector3(x, hg(i, j), z) - C)
			nrm.append(Vector3(hg(i - 1, j) - hg(i + 1, j), 2.0 * S, hg(i, j - 1) - hg(i, j + 1)).normalized())
			var t := _subida(x, z)
			cols.append(Color(1.0 - 0.75 * t, 0.0, 0.75 * t, 0.0))      # pesos dos solos: seco, areia, rocha, barro
			uv2.append(Vector2(_terra(x, z), 0.0))                      # terra batida, úmido
	var idx := PackedInt32Array()
	for j in d - 1:
		for i in w - 1:
			var a := j * w + i
			idx.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var imp := ImporterMesh.new()
	imp.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, m_terr)
	imp.generate_lods(25.0, 60.0, [])
	var mi := MeshInstance3D.new()
	mi.name = "terreno"
	mi.mesh = imp.get_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = C
	var body := StaticBody3D.new()
	body.name = "chao"                   # map.gd _relevo procura "terreno/chao"
	var cs := CollisionShape3D.new()
	var hs := HeightMapShape3D.new()
	hs.map_width = w
	hs.map_depth = d
	var hd := PackedFloat32Array()
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			hd.append(hg(i, j) / S)
	hs.map_data = hd
	cs.shape = hs
	cs.scale = Vector3(S, S, S)
	cs.position = Vector3(-EXT + (i0 + (w - 1) * 0.5) * S, 0, -EXT + (j0 + (d - 1) * 0.5) * S) - C
	body.add_child(cs)
	mi.add_child(body)
	return mi

func _malha(m, C: Vector3, mat: Material, lod: bool) -> Mesh:
	var arr := KIT.arrays(m, C)
	if lod and m.i.size() / 3 >= LOD_MIN:
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mat)
		im.generate_lods(25.0, 60.0, [])
		return im.get_mesh()
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, mat)
	return am

func _mi(root: Node, pai: Node, nome: String, mesh: Mesh, C: Vector3, alcance: float, sombra: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nome
	mi.mesh = mesh
	mi.position = C
	mi.visibility_range_end = alcance
	if not sombra:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mi)
	mi.owner = root
	return mi

func _bloco(tx: int, tz: int) -> String:
	var key := "%d_%d" % [tx, tz]
	var C := Vector3((tx + 0.5) * TILE, 0, (tz + 0.5) * TILE)
	var root := Node3D.new()
	root.name = "t_" + key
	var st := {"tri_pred": 0, "tri_int": 0, "tri_rec": 0, "caixas": 0, "conc": 0}
	var t := _terreno(tx, tz, C)
	if t:
		root.add_child(t)
		t.owner = root
		for c in t.get_children():
			c.owner = root
			for cc in c.get_children():
				cc.owner = root
	var bl = K.blocos.get(key)
	if bl != null:
		if bl.pred.i.size() > 0:
			_mi(root, root, "predios", _malha(bl.pred, C, m_pred, true), C, 1500.0, true)
			st.tri_pred = bl.pred.i.size() / 3
		if bl.rec.i.size() > 0:
			_mi(root, root, "recorte", _malha(bl.rec, C, m_rec, false), C, 600.0, true)
			st.tri_rec = bl.rec.i.size() / 3
		if bl.estr.i.size() > 0:
			_mi(root, root, "estrada", _malha(bl.estr, C, m_pred, false), C, 1300.0, false)
		for ck in bl.inte:
			var m = bl.inte[ck]
			if m.i.size() == 0:
				continue
			var nd := Node3D.new()
			nd.name = "dentro_" + String(ck)
			root.add_child(nd)
			nd.owner = root
			_mi(root, nd, "interior", _malha(m, C, m_pred, false), C, 70.0, false)
			st.tri_int += m.i.size() / 3
		if not bl.col.is_empty():
			var body := StaticBody3D.new()
			body.name = "colisao"            # doors.gd _take_over acha as caixas das portas aqui
			root.add_child(body)
			body.owner = root
			for cb in bl.col:
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = cb[1]
				cs.shape = bs
				cs.transform = cb[0]
				body.add_child(cs)
				cs.owner = root
			st.caixas = bl.col.size()
		if bl.conc.size() > 0:
			var body := StaticBody3D.new()
			body.name = "predios_col"        # map.gd _two_sided liga o backface_collision
			root.add_child(body)
			body.owner = root
			var sh := ConcavePolygonShape3D.new()
			sh.set_faces(bl.conc)
			sh.backface_collision = true
			var cs := CollisionShape3D.new()
			cs.shape = sh
			body.add_child(cs)
			cs.owner = root
			st.conc = bl.conc.size() / 3
	if key == "0_0" and hz != null and hz.pred.i.size() > 0:
		# nome que nenhum script do jogo mexe (visao.gd mexe em "predios"/"interior"; setores.gd em "predios_det"/"sombra_")
		_mi(root, root, "horizonte", _malha(hz.pred, C, m_pred, false), C, 0.0, false)
	if root.get_child_count() == 0:
		root.free()
		return ""
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, OUT + "tiles/t_" + key + ".scn", ResourceSaver.FLAG_COMPRESS)
	root.free()
	print("bloco ", key, " ", st)
	return key

# ================================================================ dados do jogo
func _salva_meta(path: String, metas: Dictionary) -> void:
	var r := Resource.new()
	for k in metas:
		r.set_meta(k, metas[k])
	ResourceSaver.save(r, path)

func _dados() -> void:
	_salva_meta(OUT + "doors.res", {"d": K.portas, "n": 7})
	_salva_meta(OUT + "glass.res", {"v": K.vid_v, "o": K.vid_o, "m": K.vid_m})
	_salva_meta(OUT + "loot.res", {"pts": PackedFloat32Array()})      # Contra Squad: nada no chão (main.gd setup_empty)
	_texto(OUT + "ramps.json", JSON.stringify(K.rampas))
	# beira do chão no formato de map_deserto/borda.json (para uma "saia" feita pelo jogo, se não usarem o "horizonte")
	var pp := []
	var hs := []
	for p in _beira():
		pp.append([snappedf(p.x, 0.1), snappedf(p.y, 0.1)])
		hs.append(snappedf(altura(p.x, p.y), 0.01))
	_texto(OUT + "borda.json", JSON.stringify({"ext": EXT, "passo": S, "p": pp, "h": hs}))
	# o jogo lê o info.json (scripts/mapa_perfil.gd cs_info): bases de cada rodada, meia largura, onde todo mundo
	# espera antes da partida (céu aberto), o gás (opcional) e os lugares com nome do minimapa
	var bd := []
	for v in BORDA:
		bd.append([snappedf(v.x, 0.01), snappedf(v.y, 0.01)])
	_texto(OUT + "info.json", JSON.stringify({"nome": L.get("nome", ""), "ext": EXT, "y0": Y0, "meio": MEIO, "muro": MURO,
		"centro": [0.0, 0.0], "borda": bd, "pads": L.pads, "espera": L.get("espera", [0.0, 0.0]),
		"gas_r0": float(L.get("gas_r0", 95.0)), "gas": L.get("gas", {}), "lugares": L.get("lugares", []),
		"predios": L.predios.size()}))
	print("portas ", K.portas.size() / 7, " vidros ", K.vid_o.size() - 1, " escadas ", K.rampas.size(), " loot ignorado ", K.loot.size() / 3)
