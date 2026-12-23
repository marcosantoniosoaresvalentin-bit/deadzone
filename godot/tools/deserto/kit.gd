## CÂNION RUBRO — kit de montagem (ferramenta, não vai para o jogo): junta as peças dos prédios, estradas e objetos
## por bloco de 256 m no formato dos prédios do mapa (map_deserto/shaders/predios.gdshaderinc):
##   COLOR = cor em sRGB, UV = textura (metros / tamanho do ladrilho), UV2 = (camada + degraus x 64, aspereza x 255 + metal x 255/256)
## e guarda as colisões (caixas e malhas), as portas, os vidros, as escadas e os pontos de loot de cada peça.
## Godot: frente do triângulo = vértices no sentido horário vistos de fora (tri() acerta pela normal).
extends RefCounted

const TILE := 256.0

class Malha:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

class Bloco:
	var k := Vector2i.ZERO
	var pred := Malha.new()        # casca dos prédios, estradas, objetos grandes (vista de longe)
	var rec := Malha.new()         # recorte (alambrado, folhas)
	var estr := Malha.new()        # asfalto e ferrovia (sem LOD: não afunda no chão de longe)
	var inte := {}                 # móveis e paredes de dentro (só de perto), em pedaços de 64 m: "cx_cz" -> Malha
	var col: Array = []            # [Transform3D, Vector3 tamanho]
	var conc := PackedVector3Array()   # triângulos de colisão (telhados inclinados, formas)

var blocos := {}
var cur: Bloco
var cel := ""                      # pedaço de 64 m do prédio atual (malhas de dentro)
var cel_fixo := ""                 # se tiver: as malhas de dentro vão para este pedaço (um por prédio)
var alvo := "pred"
var tinta := Color.WHITE           # cor do prédio atual (multiplica a do material)
var MAT := {}
# dados globais (coordenadas do mundo)
var portas := PackedFloat32Array()
var vid_v := PackedVector3Array()
var vid_o := PackedInt32Array()
var vid_m := PackedByteArray()
var loot := PackedFloat32Array()
var rampas: Array = []
var chao_marcas: Array = []        # [x0, x1, z0, z1, código do passo] (pisos dos prédios)

## camadas da Texture2DArray (mesma ordem de tools/deserto/texturas.py CAMADAS + RECORTE)
const CAMADA := {"branco": 0, "adobe": 1, "reboco": 2, "tijolo": 3, "madeira": 4, "piso_madeira": 5, "zinco": 6,
	"ferrugem": 7, "concreto": 8, "bloco": 9, "ceramica": 10, "ladrilho": 11, "telha": 12, "asfalto": 13, "estrada": 14,
	"cascalho": 15, "veneziana": 16, "placas": 17, "placas2": 18, "lona": 19, "aluminio": 20, "sacos": 21, "terra_piso": 22,
	"faixa": 23, "heli": 24, "madeira_escura": 25, "pedra": 26, "tecido": 27, "palmeira": 28, "cacto": 29, "porta": 30,
	"chapa": 31, "portao": 32, "letreiros": 33, "palha": 34, "detalhes": 35,
	"grade": 36, "folha": 37, "caixilho": 38}

func _init() -> void:
	# nome: [camada, aspereza, metal, cor sRGB, ladrilho (m), degraus]
	_m("adobe", "adobe", 0.95, 0.0, Color(1, 1, 1), Vector2(2.4, 2.4))
	_m("reboco", "reboco", 0.9, 0.0, Color(1, 1, 1), Vector2(2.2, 2.2))
	_m("reboco_int", "reboco", 0.85, 0.0, Color(0.96, 0.94, 0.89), Vector2(2.2, 2.2))
	_m("tijolo", "tijolo", 0.9, 0.0, Color(1, 1, 1), Vector2(1.0, 0.9))
	_m("madeira", "madeira", 0.85, 0.0, Color(1, 1, 1), Vector2(1.2, 2.4))
	_m("piso_madeira", "piso_madeira", 0.7, 0.0, Color(1, 1, 1), Vector2(1.6, 1.6))
	_m("zinco", "zinco", 0.5, 0.4, Color(1, 1, 1), Vector2(2.0, 2.0))
	_m("ferrugem", "ferrugem", 0.8, 0.3, Color(1, 1, 1), Vector2(2.0, 2.0))
	_m("concreto", "concreto", 0.92, 0.0, Color(1, 1, 1), Vector2(2.4, 2.4))
	_m("bloco", "bloco", 0.92, 0.0, Color(1, 1, 1), Vector2(1.2, 1.2))
	_m("ceramica", "ceramica", 0.6, 0.0, Color(1, 1, 1), Vector2(1.2, 1.2))
	_m("ladrilho", "ladrilho", 0.4, 0.0, Color(1, 1, 1), Vector2(1.2, 1.2))
	_m("telha", "telha", 0.8, 0.0, Color(1, 1, 1), Vector2(1.5, 1.6))
	_m("asfalto", "asfalto", 0.95, 0.0, Color(1, 1, 1), Vector2(5.0, 5.0), 1)
	_m("estrada", "estrada", 0.95, 0.0, Color(1, 1, 1), Vector2(1.0, 8.0), 2)
	_m("cascalho", "cascalho", 1.0, 0.0, Color(1, 1, 1), Vector2(1.6, 1.6), 1)
	_m("veneziana", "veneziana", 0.8, 0.0, Color(1, 1, 1), Vector2(1, 1))
	_m("placas", "placas", 0.7, 0.0, Color(1, 1, 1), Vector2(1, 1))
	_m("placas2", "placas2", 0.7, 0.0, Color(1, 1, 1), Vector2(1, 1))
	_m("lona", "lona", 0.95, 0.0, Color(1, 1, 1), Vector2(2.0, 2.0))
	_m("aluminio", "aluminio", 0.45, 0.6, Color(1, 1, 1), Vector2(3.0, 3.0))
	_m("sacos", "sacos", 1.0, 0.0, Color(1, 1, 1), Vector2(1.0, 0.8))
	_m("terra_piso", "terra_piso", 1.0, 0.0, Color(1, 1, 1), Vector2(3.0, 3.0))
	_m("faixa", "faixa", 0.8, 0.0, Color(1, 1, 1), Vector2(1.0, 1.0))
	_m("heli", "heli", 0.9, 0.0, Color(1, 1, 1), Vector2(1, 1), 1)
	_m("madeira_escura", "madeira_escura", 0.85, 0.0, Color(1, 1, 1), Vector2(1.2, 1.2))
	_m("pedra", "pedra", 0.95, 0.0, Color(1, 1, 1), Vector2(1.6, 1.6))
	_m("tecido", "tecido", 0.95, 0.0, Color(1, 1, 1), Vector2(1, 1))
	_m("palmeira", "palmeira", 0.95, 0.0, Color(1, 1, 1), Vector2(1, 1))
	_m("cacto", "cacto", 0.9, 0.0, Color(1, 1, 1), Vector2(1, 1))
	_m("porta", "porta", 0.8, 0.0, Color(1, 1, 1), Vector2(1, 1))
	_m("metal", "branco", 0.45, 0.75, Color(0.62, 0.63, 0.64), Vector2(1, 1))
	_m("metal_escuro", "branco", 0.5, 0.7, Color(0.28, 0.29, 0.3), Vector2(1, 1))
	_m("pintura", "branco", 0.75, 0.0, Color(0.92, 0.9, 0.85), Vector2(1, 1))
	_m("plastico", "branco", 0.6, 0.0, Color(0.85, 0.85, 0.85), Vector2(1, 1))
	_m("borracha", "branco", 0.95, 0.0, Color(0.12, 0.12, 0.12), Vector2(1, 1))
	_m("grade", "grade", 0.6, 0.5, Color(1, 1, 1), Vector2(2.0, 2.0))
	_m("folha", "folha", 0.9, 0.0, Color(1, 1, 1), Vector2(1, 1))
	_m("planta", "branco", 0.95, 0.0, Color(1, 1, 1), Vector2(1, 1))
	_m("ripas", "portao", 0.8, 0.0, Color(1, 1, 1), Vector2(1.2, 1.2))           # venezianas pintadas (lâminas; cor no vértice)
	# galpões, objetos e construções especiais
	_m("chapa", "chapa", 0.5, 0.15, Color(1, 1, 1), Vector2(2.0, 2.0))          # telha/chapa trapezoidal (cor no vértice)
	_m("portao", "portao", 0.5, 0.25, Color(1, 1, 1), Vector2(2.0, 2.0))        # porta de enrolar (lâminas)
	_m("letreiros", "letreiros", 0.65, 0.0, Color(1, 1, 1), Vector2(1, 1))      # letreiros 2 (faixas de 1/8)
	_m("palha", "palha", 1.0, 0.0, Color(1, 1, 1), Vector2(1.2, 1.2))           # feno / palha
	_m("caixilho", "caixilho", 0.5, 0.4, Color(1, 1, 1), Vector2(1, 1))          # caixilho de aço das janelas (recorte)
	_m("tinta", "branco", 0.5, 0.05, Color(1, 1, 1), Vector2(1, 1))             # chapa pintada lisa (veículos, tanques)
	_m("detalhes", "detalhes", 0.7, 0.0, Color(1, 1, 1), Vector2(1, 1))          # atlas de detalhes (regiões: ver texturas.py detalhes())
	_m("carga", "detalhes", 0.85, 0.0, Color(1, 1, 1), Vector2(1, 1))            # caixotes e caixas (metade de baixo do atlas)

func _m(nome: String, cam: String, r: float, me: float, c: Color, t: Vector2, deg := 0) -> void:
	var l: int = CAMADA[cam]
	var uv2 := Vector2(float(l + clampi(deg, 0, 63) * 64), float(clampi(roundi(r * 255.0), 0, 255)) + float(clampi(roundi(me * 255.0), 0, 255)) / 256.0)
	MAT[nome] = {"uv2": uv2, "c": c, "t": t, "rec": cam == "grade" or cam == "folha" or cam == "caixilho"}

# ---------------------------------------------------------------- blocos
func sel(p: Vector3) -> void:
	cel = cel_fixo if cel_fixo != "" else "%d_%d" % [floori(p.x / 64.0), floori(p.z / 64.0)]
	var k := Vector2i(floori(p.x / TILE), floori(p.z / TILE))
	var key := "%d_%d" % [k.x, k.y]
	if not blocos.has(key):
		var b := Bloco.new()
		b.k = k
		blocos[key] = b
	cur = blocos[key]

func _malha(mat: Dictionary) -> Malha:
	if mat.rec:
		return cur.rec
	if alvo == "estr":
		return cur.estr
	if alvo == "inte":
		if not cur.inte.has(cel):
			cur.inte[cel] = Malha.new()
		return cur.inte[cel]
	return cur.pred

# ---------------------------------------------------------------- vértices
func _cor(mat: Dictionary, c: Color) -> Color:
	var m: Color = mat.c
	return Color(m.r * c.r * tinta.r, m.g * c.g * tinta.g, m.b * c.b * tinta.b, 1.0)

## quadrilátero p0..p3 (em volta), normal n, uvs nos 4 cantos
func quad(nome: String, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2, c := Color.WHITE) -> void:
	var mat: Dictionary = MAT[nome]
	var m := _malha(mat)
	var cc := _cor(mat, c)
	var k := m.v.size()
	for pr in [[p0, u0], [p1, u1], [p2, u2], [p3, u3]]:
		m.v.append(pr[0])
		m.n.append(n)
		m.uv.append(pr[1])
		m.uv2.append(mat.uv2)
		m.c.append(cc)
	_tri(m, k, k + 1, k + 2)
	_tri(m, k, k + 2, k + 3)

## quadrilátero com uma normal em cada canto (superfícies curvas lisas)
func quad_n(nome: String, P: Array, N: Array, U: Array, c := Color.WHITE) -> void:
	var mat: Dictionary = MAT[nome]
	var m := _malha(mat)
	var cc := _cor(mat, c)
	var k := m.v.size()
	for q in 4:
		m.v.append(P[q])
		m.n.append(N[q])
		m.uv.append(U[q])
		m.uv2.append(mat.uv2)
		m.c.append(cc)
	_tri(m, k, k + 1, k + 2)
	_tri(m, k, k + 2, k + 3)

## triângulo com uma normal em cada canto (cantos de superfícies lisas)
func tri_n(nome: String, P: Array, N: Array, U: Array, c := Color.WHITE) -> void:
	var mat: Dictionary = MAT[nome]
	var m := _malha(mat)
	var cc := _cor(mat, c)
	var k := m.v.size()
	for q in 3:
		m.v.append(P[q])
		m.n.append(N[q])
		m.uv.append(U[q])
		m.uv2.append(mat.uv2)
		m.c.append(cc)
	_tri(m, k, k + 1, k + 2)

func tri(nome: String, p0: Vector3, p1: Vector3, p2: Vector3, n: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, c := Color.WHITE) -> void:
	var mat: Dictionary = MAT[nome]
	var m := _malha(mat)
	var cc := _cor(mat, c)
	var k := m.v.size()
	for pr in [[p0, u0], [p1, u1], [p2, u2]]:
		m.v.append(pr[0])
		m.n.append(n)
		m.uv.append(pr[1])
		m.uv2.append(mat.uv2)
		m.c.append(cc)
	_tri(m, k, k + 1, k + 2)

func _tri(m: Malha, a: int, b: int, c: int) -> void:
	var fn := (m.v[b] - m.v[a]).cross(m.v[c] - m.v[a])
	if fn.dot(m.n[a] + m.n[b] + m.n[c]) > 0.0:
		m.i.append_array([a, c, b])
	else:
		m.i.append_array([a, b, c])

## UV pelo mundo numa face de normal n (paredes vizinhas continuam a textura)
func uvw(nome: String, p: Vector3, n: Vector3) -> Vector2:
	var t: Vector2 = MAT[nome].t
	if absf(n.y) > 0.95:
		return Vector2(p.x / t.x, p.z / t.y)
	var tg := Vector3(n.z, 0.0, -n.x).normalized()
	var bt := n.cross(tg).normalized()
	if bt.y < 0.0:
		bt = -bt
	return Vector2(p.dot(tg) / t.x, -p.dot(bt) / t.y)

## quadrilátero com UV pelo mundo
func face(nome: String, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, c := Color.WHITE) -> void:
	var n := (p1 - p0).cross(p2 - p0)
	if n.length() < 1e-8:
		n = (p2 - p0).cross(p3 - p0)
	n = n.normalized()
	quad(nome, p0, p1, p2, p3, n, uvw(nome, p0, n), uvw(nome, p1, n), uvw(nome, p2, n), uvw(nome, p3, n), c)

## mesma coisa, mas com a normal escolhida (a face aponta para "fora")
func face_n(nome: String, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, c := Color.WHITE) -> void:
	quad(nome, p0, p1, p2, p3, n, uvw(nome, p0, n), uvw(nome, p1, n), uvw(nome, p2, n), uvw(nome, p3, n), c)

func tri_w(nome: String, p0: Vector3, p1: Vector3, p2: Vector3, n: Vector3, c := Color.WHITE) -> void:
	tri(nome, p0, p1, p2, n, uvw(nome, p0, n), uvw(nome, p1, n), uvw(nome, p2, n), c)

# ---------------------------------------------------------------- cor por vértice (sujeira, desgaste) e decalques
## quadrilátero com uma cor em cada canto (a cor do material multiplica todas)
func quad_cv(nome: String, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2, c0: Color, c1: Color, c2: Color, c3: Color) -> void:
	var mat: Dictionary = MAT[nome]
	var m := _malha(mat)
	var k := m.v.size()
	for pr in [[p0, u0, c0], [p1, u1, c1], [p2, u2, c2], [p3, u3, c3]]:
		m.v.append(pr[0])
		m.n.append(n)
		m.uv.append(pr[1])
		m.uv2.append(mat.uv2)
		m.c.append(_cor(mat, pr[2]))
	_tri(m, k, k + 1, k + 2)
	_tri(m, k, k + 2, k + 3)

## quadrilátero com normal e cor em cada canto (cantos arredondados com sujeira)
func quad_nc(nome: String, P: Array, N: Array, U: Array, C: Array) -> void:
	var mat: Dictionary = MAT[nome]
	var m := _malha(mat)
	var k := m.v.size()
	for q in 4:
		m.v.append(P[q])
		m.n.append(N[q])
		m.uv.append(U[q])
		m.uv2.append(mat.uv2)
		m.c.append(_cor(mat, C[q]))
	_tri(m, k, k + 1, k + 2)
	_tri(m, k, k + 2, k + 3)

## quadrilátero com UV pelo mundo e uma cor em cada canto (normal escolhida)
func face_cv(nome: String, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, c0: Color, c1: Color, c2: Color, c3: Color) -> void:
	quad_cv(nome, p0, p1, p2, p3, n, uvw(nome, p0, n), uvw(nome, p1, n), uvw(nome, p2, n), uvw(nome, p3, n), c0, c1, c2, c3)

## versão "decalque" de um material (mesma textura e cor; o vértice anda um pouquinho para a câmera, então uma
## faixa encostada na parede fica sempre na frente dela sem piscar): sujeira, manchas, faixas pintadas
func decal(nome: String, deg := 1) -> String:
	var key := "%s~%d" % [nome, deg]
	if not MAT.has(key):
		var m: Dictionary = (MAT[nome] as Dictionary).duplicate()
		var u: Vector2 = m.uv2
		m.uv2 = Vector2(u.x + 64.0 * deg, u.y)
		MAT[key] = m
	return key

## cor da sujeira na altura y (mundo): opts "suj" = [y do chão, altura da faixa, cor da sujeira (multiplica)]
static func cor_suj(suj: Array, y: float, c: Color) -> Color:
	var t := clampf((y - float(suj[0])) / maxf(float(suj[1]), 0.01), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var s: Color = suj[2]
	return Color(c.r * lerpf(s.r, 1.0, t), c.g * lerpf(s.g, 1.0, t), c.b * lerpf(s.b, 1.0, t), 1.0)

const FACES := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(0, -1, 0)]
const F_PX := 1
const F_NX := 2
const F_PZ := 4
const F_NZ := 8
const F_PY := 16
const F_NY := 32

## caixa (xf: posição e giro do centro; size: medidas). mats: um nome ou [px, nx, pz, nz, py, ny].
## opts: skip (bits F_*), uvbox (textura inteira em cada face), uvr (Rect2 da textura nas faces), cols (cor por face)
func caixa(mats, xf: Transform3D, size: Vector3, c := Color.WHITE, opts := {}) -> void:
	var skip: int = opts.get("skip", 0)
	var uvbox: bool = opts.get("uvbox", false)
	var uvr: Rect2 = opts.get("uvr", Rect2(0, 0, 1, 1))
	var h := size * 0.5
	for f in 6:
		if skip & (1 << f):
			continue
		var nome: String = mats if mats is String else String(mats[f])
		if nome == "":
			continue
		var n: Vector3 = FACES[f]
		var t := Vector3(0, 0, -1) if f < 2 else (Vector3(1, 0, 0) if f < 4 else Vector3(1, 0, 0))
		if f == 1:
			t = Vector3(0, 0, 1)
		elif f == 3:
			t = Vector3(-1, 0, 0)
		var b := n.cross(t)
		if f >= 4:
			b = Vector3(0, 0, 1) if f == 4 else Vector3(0, 0, -1)
			t = Vector3(1, 0, 0)
		var hn := absf(n.dot(h))
		var ht := absf(t.dot(h))
		var hb := absf(b.dot(h))
		var cc := n * hn
		var P := [cc - t * ht - b * hb, cc + t * ht - b * hb, cc + t * ht + b * hb, cc - t * ht + b * hb]
		var nw := (xf.basis * n).normalized()
		var fc: Color = c
		if opts.has("cols"):
			fc = opts.cols[f]
		var W: Array = []
		for p in P:
			W.append(xf * (p as Vector3))
		if opts.has("suj"):
			# sujeira subindo do chão: cor por vértice pela altura no mundo (opts "suj" = [y do chão, altura, cor])
			var sj: Array = opts.suj
			var C4 := [cor_suj(sj, W[0].y, fc), cor_suj(sj, W[1].y, fc), cor_suj(sj, W[2].y, fc), cor_suj(sj, W[3].y, fc)]
			if uvbox or opts.has("uvr"):
				var u2 := [Vector2(uvr.position.x, uvr.end.y), Vector2(uvr.end.x, uvr.end.y), Vector2(uvr.end.x, uvr.position.y), Vector2(uvr.position.x, uvr.position.y)]
				quad_cv(nome, W[0], W[1], W[2], W[3], nw, u2[0], u2[1], u2[2], u2[3], C4[0], C4[1], C4[2], C4[3])
			else:
				face_cv(nome, W[0], W[1], W[2], W[3], nw, C4[0], C4[1], C4[2], C4[3])
		elif uvbox or opts.has("uvr"):
			var u := [Vector2(uvr.position.x, uvr.end.y), Vector2(uvr.end.x, uvr.end.y), Vector2(uvr.end.x, uvr.position.y), Vector2(uvr.position.x, uvr.position.y)]
			quad(nome, W[0], W[1], W[2], W[3], nw, u[0], u[1], u[2], u[3], fc)
		else:
			face_n(nome, W[0], W[1], W[2], W[3], nw, fc)

## caixa alinhada (sem giro) de "a" (canto de baixo) até "b" (canto de cima)
func cx(mats, a: Vector3, b: Vector3, c := Color.WHITE, opts := {}) -> void:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	caixa(mats, Transform3D(Basis(), (lo + hi) * 0.5), hi - lo, c, opts)

## viga de "a" até "b" (largura w, altura h)
func viga(nome: String, a: Vector3, b: Vector3, w: float, h: float, c := Color.WHITE) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.001:
		return
	var z := d / L
	var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.FORWARD
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	caixa(nome, Transform3D(Basis(x, y, z), (a + b) * 0.5), Vector3(w, h, L), c)

## cilindro em pé (centro da base em p), lados lisos; r_topo < 0 = mesmo raio
func cilindro(nome: String, p: Vector3, r: float, h: float, seg := 10, c := Color.WHITE, tampa := true, r_topo := -1.0) -> void:
	var rt := r if r_topo < 0.0 else r_topo
	var t: Vector2 = MAT[nome].t
	var sl := (r - rt) / maxf(h, 0.001)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var n0 := (d0 + Vector3(0, sl, 0)).normalized()
		var n1 := (d1 + Vector3(0, sl, 0)).normalized()
		var u0 := float(i) / seg * TAU * r / t.x
		var u1 := float(i + 1) / seg * TAU * r / t.x
		quad_n(nome, [p + d0 * r, p + d1 * r, p + d1 * rt + Vector3(0, h, 0), p + d0 * rt + Vector3(0, h, 0)], [n0, n1, n1, n0],
			[Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, -h / t.y), Vector2(u0, -h / t.y)], c)
		if tampa and rt > 0.001:
			tri(nome, p + Vector3(0, h, 0), p + d0 * rt + Vector3(0, h, 0), p + d1 * rt + Vector3(0, h, 0), Vector3.UP,
				Vector2(0.5, 0.5), Vector2(0.5 + d0.x * 0.5, 0.5 + d0.z * 0.5), Vector2(0.5 + d1.x * 0.5, 0.5 + d1.z * 0.5), c)

## tubo de "a" até "b" (raio ra na ponta a, rb na ponta b), lados lisos
func tubo(nome: String, a: Vector3, b: Vector3, r: float, seg := 8, c := Color.WHITE, tampas := true, rb := -1.0) -> void:
	var r2 := r if rb < 0.0 else rb
	var d := b - a
	var L := d.length()
	if L < 0.001:
		return
	var z := d / L
	var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	var t: Vector2 = MAT[nome].t
	var sl := (r - r2) / L
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := x * cos(a0) + y * sin(a0)
		var d1 := x * cos(a1) + y * sin(a1)
		var n0 := (d0 + z * sl).normalized()
		var n1 := (d1 + z * sl).normalized()
		var u0 := float(i) / seg * TAU * r / t.x
		var u1 := float(i + 1) / seg * TAU * r / t.x
		quad_n(nome, [a + d0 * r, a + d1 * r, b + d1 * r2, b + d0 * r2], [n0, n1, n1, n0],
			[Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, -L / t.y), Vector2(u0, -L / t.y)], c)
		if tampas:
			tri(nome, a, a + d1 * r, a + d0 * r, -z, Vector2(0.5, 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5), c)
			if r2 > 0.001:
				tri(nome, b, b + d0 * r2, b + d1 * r2, z, Vector2(0.5, 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5), c)

## sólido de revolução em volta do eixo y (perfil: [Vector2(raio, altura)] de baixo para cima), em p
func torno(nome: String, p: Vector3, perfil: Array, seg := 12, c := Color.WHITE, esc := Vector3.ONE, inv := false, urep := -1.0) -> void:
	var t: Vector2 = MAT[nome].t
	var npf := perfil.size()
	# comprimento acumulado do perfil (v da textura)
	var vs := [0.0]
	for j in range(1, npf):
		vs.append(float(vs[j - 1]) + ((perfil[j] as Vector2) - (perfil[j - 1] as Vector2)).length())
	for j in npf - 1:
		var q0: Vector2 = perfil[j]
		var q1: Vector2 = perfil[j + 1]
		var tg := (q1 - q0).normalized()
		var nr := Vector2(tg.y, -tg.x)          # normal do perfil (para fora)
		if nr.x < 0.0:
			nr = -nr
		if inv:
			nr = -nr
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var c0 := Vector3(cos(a0), 0, sin(a0))
			var c1 := Vector3(cos(a1), 0, sin(a1))
			var P0 := p + Vector3(c0.x * q0.x, q0.y, c0.z * q0.x) * esc
			var P1 := p + Vector3(c1.x * q0.x, q0.y, c1.z * q0.x) * esc
			var P2 := p + Vector3(c1.x * q1.x, q1.y, c1.z * q1.x) * esc
			var P3 := p + Vector3(c0.x * q1.x, q1.y, c0.z * q1.x) * esc
			var N0 := (Vector3(c0.x * nr.x, nr.y, c0.z * nr.x) / esc).normalized()
			var N1 := (Vector3(c1.x * nr.x, nr.y, c1.z * nr.x) / esc).normalized()
			var ur := urep if urep > 0.0 else TAU * 0.5 / t.x
			var u0 := float(i) / seg * ur
			var u1 := float(i + 1) / seg * ur
			quad_n(nome, [P0, P1, P2, P3], [N0, N1, N1, N0],
				[Vector2(u0, -float(vs[j]) / t.y), Vector2(u1, -float(vs[j]) / t.y), Vector2(u1, -float(vs[j + 1]) / t.y), Vector2(u0, -float(vs[j + 1]) / t.y)], c)

## pedra: icosfera deformada (ruído pelo seed), achatada; p = centro da base
func pedra(nome: String, p: Vector3, r: float, seed: int, achata := 0.65, sub := 1, c := Color.WHITE) -> void:
	var V: Array = []
	var F: Array = []
	var g := (1.0 + sqrt(5.0)) * 0.5
	for q in [[-1, g, 0], [1, g, 0], [-1, -g, 0], [1, -g, 0], [0, -1, g], [0, 1, g], [0, -1, -g], [0, 1, -g], [g, 0, -1], [g, 0, 1], [-g, 0, -1], [-g, 0, 1]]:
		V.append(Vector3(q[0], q[1], q[2]).normalized())
	F = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for it in sub:
		var meio := {}
		var NF := []
		for f in F:
			var m := []
			for e in 3:
				var a: int = f[e]
				var bb: int = f[(e + 1) % 3]
				var key := "%d_%d" % [mini(a, bb), maxi(a, bb)]
				if not meio.has(key):
					V.append(((V[a] as Vector3) + (V[bb] as Vector3)).normalized())
					meio[key] = V.size() - 1
				m.append(meio[key])
			NF.append([f[0], m[0], m[2]])
			NF.append([f[1], m[1], m[0]])
			NF.append([f[2], m[2], m[1]])
			NF.append([m[0], m[1], m[2]])
		F = NF
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var ph := Vector3(rng.randf() * 10, rng.randf() * 10, rng.randf() * 10)
	var ax := Vector3(rng.randf_range(0.8, 1.3), achata, rng.randf_range(0.8, 1.25))
	var P2 := []
	for v in V:
		var vv := v as Vector3
		var nz := sin(vv.x * 3.1 + ph.x) * 0.5 + sin(vv.y * 2.7 + ph.y + vv.z * 1.3) * 0.35 + sin(vv.z * 3.7 + ph.z) * 0.3
		var rr := r * (1.0 + nz * 0.16)
		var q := vv * rr * ax
		q.y = maxf(q.y, -r * 0.25)
		P2.append(p + q + Vector3(0, r * 0.18, 0))
	# normais pelos triângulos (cara de pedra lascada)
	var t: Vector2 = MAT[nome].t
	for f in F:
		var a: Vector3 = P2[f[0]]
		var bq: Vector3 = P2[f[1]]
		var cq: Vector3 = P2[f[2]]
		var nn := (bq - a).cross(cq - a).normalized()
		if nn.dot((a + bq + cq) / 3.0 - p) < 0.0:
			nn = -nn
		tri(nome, a, bq, cq, nn, uvw(nome, a, nn), uvw(nome, bq, nn), uvw(nome, cq, nn), c)

## meia esfera / cúpula (centro da base em p)
func cupula(nome: String, p: Vector3, r: float, seg := 16, aneis := 6, c := Color.WHITE) -> void:
	var t: Vector2 = MAT[nome].t
	for j in aneis:
		var b0 := PI * 0.5 * j / aneis
		var b1 := PI * 0.5 * (j + 1) / aneis
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var q := []
			for ab in [[a0, b0], [a1, b0], [a1, b1], [a0, b1]]:
				q.append(Vector3(cos(ab[0]) * cos(ab[1]), sin(ab[1]), sin(ab[0]) * cos(ab[1])))
			var n := ((q[0] + q[1] + q[2] + q[3]) as Vector3).normalized()
			quad(nome, p + q[0] * r, p + q[1] * r, p + q[2] * r, p + q[3] * r, n,
				Vector2(a0 * r / t.x, -b0 * r / t.y), Vector2(a1 * r / t.x, -b0 * r / t.y), Vector2(a1 * r / t.x, -b1 * r / t.y), Vector2(a0 * r / t.x, -b1 * r / t.y), c)

# ---------------------------------------------------------------- colisão e dados
func col(xf: Transform3D, size: Vector3) -> void:
	if size.x < 0.02 or size.y < 0.02 or size.z < 0.02:
		return
	cur.col.append([xf, size])

func col_cx(a: Vector3, b: Vector3) -> void:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	col(Transform3D(Basis(), (lo + hi) * 0.5), hi - lo)

## caixa que aparece e bate
func solido(mats, xf: Transform3D, size: Vector3, c := Color.WHITE, opts := {}) -> void:
	caixa(mats, xf, size, c, opts)
	col(xf, size)

func solido_cx(mats, a: Vector3, b: Vector3, c := Color.WHITE, opts := {}) -> void:
	cx(mats, a, b, c, opts)
	col_cx(a, b)

func col_tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	cur.conc.append_array([a, b, c])

func col_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	cur.conc.append_array([a, b, c, a, c, d])

## porta: centro da soleira (mundo), eixo da parede (0 = parede ao longo de x), largura, lado da dobradiça, é de entrada
func porta(cen: Vector3, ax: int, w: float, hs: float, fora: bool) -> void:
	portas.append_array([cen.x, cen.z, cen.y, float(ax), w, hs, 1.0 if fora else 0.0])
	var sz := Vector3(w, 2.2, 0.1) if ax == 0 else Vector3(0.1, 2.2, w)
	col(Transform3D(Basis(), cen + Vector3(0, 1.1, 0)), sz)

## vidraça: 4 cantos no mundo (em volta)
func vidro(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, m := 0) -> void:
	vid_o.append(vid_v.size())
	vid_v.append_array([p0, p1, p2, p0, p2, p3])
	vid_m.append(m)

func fecha_vidros() -> void:
	vid_o.append(vid_v.size())

func ponto_loot(p: Vector3) -> void:
	loot.append_array([p.x, p.y, p.z])

## escada (cunha sólida feita pelo map.gd): x0..x1, z0..z1 no mundo, eixo da subida, de a0 (embaixo) até a1 (em cima)
func rampa(x0: float, x1: float, z0: float, z1: float, ax: int, a0: float, a1: float, y0: float, y1: float) -> void:
	rampas.append([snappedf(minf(x0, x1), 0.001), snappedf(maxf(x0, x1), 0.001), snappedf(minf(z0, z1), 0.001), snappedf(maxf(z0, z1), 0.001),
		ax, snappedf(a0, 0.001), snappedf(a1, 0.001), snappedf(y0, 0.001), snappedf(y1, 0.001)])

# ---------------------------------------------------------------- gravar
## malha de um bloco (vértices relativos ao centro C)
static func arrays(m: Malha, C: Vector3) -> Array:
	var v := PackedVector3Array()
	v.resize(m.v.size())
	for q in m.v.size():
		v[q] = m.v[q] - C
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = m.n
	arr[Mesh.ARRAY_TEX_UV] = m.uv
	arr[Mesh.ARRAY_COLOR] = m.c
	arr[Mesh.ARRAY_TEX_UV2] = m.uv2
	arr[Mesh.ARRAY_INDEX] = m.i
	return arr
