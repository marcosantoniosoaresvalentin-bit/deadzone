## CÂNION RUBRO — prédios feitos em código (ferramenta, não vai para o jogo).
## Cada prédio do layout (tools/deserto/dados/layout.json "predios") vira paredes com portas e janelas, pisos, escadas,
## telhado, varanda, placas, móveis e pontos de loot, gravados no kit (tools/deserto/kit.gd) do bloco de 256 m dele.
## Coordenadas locais: x = largura (w), z = profundidade (d) com a frente em +z, y = 0 no piso térreo.
## Portas de 1,2 m (entrada) e 1,0 m (dentro) = folhas do scripts/doors.gd; escadas de 5,2 x 3,2 m = cunhas do map.gd.
extends RefCounted

const AND := 3.2        # piso a piso
const LAJE := 0.2
const EP := 0.25        # parede de fora
const EPI := 0.12       # parede de dentro
const PW := 1.2         # porta de entrada
const PWI := 1.0        # porta de dentro
const PH := 2.2
const ESC_L := 5.2
const ESC_W := 1.2
const PARA := 0.95      # parapeito do terraço

var K
var T := Transform3D()
var b: Dictionary = {}
var rng := RandomNumberGenerator.new()
var w := 10.0
var d := 8.0
var hw := 5.0
var hd := 4.0
var n := 1
var gy := -0.4          # chão em volta (local)
var ext := "adobe"
var inn := "reboco_int"
var piso := "ceramica"
var teto := "reboco_int"
var laje_m := "concreto"
var c_ext := Color.WHITE
var c_jan := Color.WHITE
var mold := "madeira_escura"
var c_mold := Color.WHITE
var jan := {"w": 1.0, "h": 1.2, "p": 0.95, "ven": true, "vid": 0}
var ocup: Array = []    # [andar, Rect2] ocupado no piso (escada, móveis, passagem das portas)
var quartos: Array = [] # [andar, Rect2, uso]
var conta := {"predios": 0, "loot": 0, "portas": 0, "vidros": 0, "escadas": 0}

const PASTEL := [Color(0.98, 0.93, 0.8), Color(0.95, 0.84, 0.72), Color(0.86, 0.92, 0.9), Color(0.98, 0.88, 0.7),
	Color(0.9, 0.82, 0.86), Color(0.82, 0.88, 0.94), Color(1.0, 0.96, 0.88), Color(0.93, 0.78, 0.66)]
const ADOBE_T := [Color(1, 1, 1), Color(1.05, 0.95, 0.9), Color(0.95, 0.9, 0.84), Color(1.06, 1.0, 0.9), Color(0.9, 0.8, 0.74)]
const MADEIRA_T := [Color(1, 1, 1), Color(0.84, 0.82, 0.8), Color(1.1, 1.0, 0.88), Color(0.92, 0.88, 0.8)]
const VENEZ := [Color(0.35, 0.58, 0.62), Color(0.58, 0.34, 0.26), Color(0.3, 0.46, 0.34), Color(0.8, 0.62, 0.28),
	Color(0.4, 0.44, 0.62), Color(0.62, 0.5, 0.4)]
const CONCRETO_T := [Color(1, 1, 1), Color(0.95, 0.93, 0.88), Color(0.86, 0.88, 0.84)]

# ================================================================ entrada
func predio(kit, pb: Dictionary) -> void:
	K = kit
	b = pb
	rng.seed = int(b.seed)
	w = float(b.w)
	d = float(b.d)
	n = int(b.n)
	_dims()
	var k := int(b.k)
	T = Transform3D(Basis(Vector3.UP, k * PI * 0.5), Vector3(float(b.x), float(b.y), float(b.z)))
	gy = float(b.get("y_chao", float(b.y) - 0.35)) - 0.05 - float(b.y)
	K.sel(Vector3(float(b.x), 0, float(b.z)))
	K.alvo = "pred"
	ocup.clear()
	quartos.clear()
	_estilo(String(b.est))
	var tp := String(b.tipo)
	match tp:
		"casa":
			casa({"telhado": _telhado_estilo(), "escada_fora": b.has("escada_fora"), "uso": "casa"})
		"sobrado":
			casa({"telhado": "laje", "terraco": rng.randf() < 0.5, "uso": "casa"})
		"loja":
			casa({"telhado": "laje", "vitrine": true, "uso": "loja"})
		"prefeitura":
			casa({"telhado": "laje", "terraco": true, "uso": "escritorio", "placa": ["placas", 4], "torre": true, "colunas": true})
		"hotel":
			casa({"telhado": "laje", "terraco": true, "uso": "hotel", "placa": ["placas", 1]})
		"banco":
			casa({"telhado": "laje", "uso": "banco", "placa": ["placas", 3], "grade": true})
		"mercado":
			casa({"telhado": "laje", "vitrine": true, "uso": "loja", "placa": ["placas", 2]})
		"loja_posto":
			c_ext = Color(0.97, 0.95, 0.92)
			casa({"telhado": "laje", "vitrine": true, "uso": "loja", "placa": ["placas", 0], "toldo": true})
		"lanchonete":
			casa({"telhado": "laje", "vitrine": true, "uso": "lanchonete", "placa": ["placas", 6]})
		"escritorio":
			casa({"telhado": "laje", "terraco": n > 1, "uso": "escritorio"})
		"pousada":
			casa({"telhado": "laje", "terraco": true, "uso": "hotel"})
		"casa_fazenda":
			casa({"telhado": "duas", "uso": "casa", "telha": "telha"})
		"estacao":
			casa({"telhado": "duas", "uso": "estacao", "placa": ["placas", 7], "telha": "telha"})
		"qg":
			casa({"telhado": "laje", "terraco": true, "uso": "escritorio", "placa": ["placas2", 1]})
		"quartel":
			casa({"telhado": "laje", "uso": "quartel"})
		"alojamento":
			casa({"telhado": "duas", "uso": "quartel", "telha": "zinco"})
		"motel":
			motel()
		"barraco":
			barraco()
		"trailer":
			trailer()
		"ruina":
			ruina()
		"galpao", "armazem", "oficina", "usina", "celeiro":
			galpao(tp)
		"hangar":
			hangar()
		"posto_cobertura":
			cobertura_posto()
		"plataforma":
			plataforma()
		"torre_vigia":
			torre_vigia()
		"torre_controle":
			casa({"telhado": "laje", "terraco": true, "uso": "escritorio", "cabine": true})
		"bunker":
			bunker()
		"observatorio":
			observatorio()
		_:
			casa({"telhado": "laje", "uso": "casa"})
	conta.predios += 1

## medidas que o tipo precisa (cabem na folga que o layout deixou)
func _dims() -> void:
	match String(b.tipo):
		"torre_vigia":
			w = 5.0
			d = 5.0
		"torre_controle":
			w = 8.2
			d = 8.2
	hw = w * 0.5
	hd = d * 0.5

func _estilo(e: String) -> void:
	c_jan = VENEZ[rng.randi() % VENEZ.size()]
	c_mold = Color.WHITE
	laje_m = "concreto"
	match e:
		"adobe":
			ext = "adobe"
			inn = "reboco_int"
			piso = "ceramica"
			teto = "madeira"
			mold = "madeira_escura"
			laje_m = "terra_piso"
			c_ext = ADOBE_T[rng.randi() % ADOBE_T.size()]
			jan = {"w": 0.9, "h": 1.0, "p": 1.05, "ven": true, "vid": 0}
		"reboco":
			ext = "reboco"
			inn = "reboco_int"
			piso = "ladrilho" if rng.randf() < 0.45 else "ceramica"
			teto = "reboco_int"
			mold = "pintura"
			c_ext = PASTEL[rng.randi() % PASTEL.size()]
			jan = {"w": 1.1, "h": 1.3, "p": 0.9, "ven": true, "vid": 0}
		"tijolo":
			ext = "tijolo"
			inn = "reboco_int"
			piso = "piso_madeira"
			teto = "reboco_int"
			mold = "concreto"
			c_ext = Color(1, 1, 1) if rng.randf() < 0.6 else Color(0.92, 0.86, 0.82)
			jan = {"w": 1.0, "h": 1.5, "p": 0.85, "ven": false, "vid": 0}
		"madeira":
			ext = "madeira"
			inn = "madeira" if rng.randf() < 0.5 else "reboco_int"
			piso = "piso_madeira"
			teto = "madeira"
			mold = "madeira_escura"
			c_ext = MADEIRA_T[rng.randi() % MADEIRA_T.size()]
			jan = {"w": 1.0, "h": 1.2, "p": 0.95, "ven": rng.randf() < 0.5, "vid": 0}
		"metal":
			ext = "zinco"
			inn = "zinco"
			piso = "concreto"
			teto = "zinco"
			mold = "metal_escuro"
			c_ext = Color(1, 1, 1) if rng.randf() < 0.5 else Color(0.9, 0.93, 0.95)
			jan = {"w": 1.4, "h": 0.8, "p": 1.6, "ven": false, "vid": 1}
		"concreto":
			ext = "concreto" if rng.randf() < 0.6 else "bloco"
			inn = "reboco_int"
			piso = "ladrilho" if rng.randf() < 0.3 else "concreto"
			teto = "reboco_int"
			mold = "metal"
			c_ext = CONCRETO_T[rng.randi() % CONCRETO_T.size()]
			jan = {"w": 1.4, "h": 1.2, "p": 1.0, "ven": false, "vid": 0}
		_:
			ext = "reboco"
			c_ext = PASTEL[0]

func _telhado_estilo() -> String:
	match String(b.est):
		"madeira":
			return "duas"
		"tijolo":
			return "duas" if rng.randf() < 0.5 else "laje"
	return "laje"

# ================================================================ peças básicas
## caixa local (cantos a e z) com materiais por face [px, nx, pz, nz, py, ny] ou um só; colide = caixa de colisão
func bx(mats, a: Vector3, z: Vector3, colide := true, c := Color.WHITE, opts := {}) -> void:
	var lo := Vector3(minf(a.x, z.x), minf(a.y, z.y), minf(a.z, z.z))
	var hi := Vector3(maxf(a.x, z.x), maxf(a.y, z.y), maxf(a.z, z.z))
	var s := hi - lo
	if s.x < 0.004 or s.y < 0.004 or s.z < 0.004:
		return
	K.caixa(mats, T * Transform3D(Basis(), (lo + hi) * 0.5), s, c, opts)
	if colide:
		_col(lo, hi)

func _col(lo: Vector3, hi: Vector3) -> void:
	K.col_cx(T * lo, T * hi)

func P(v: Vector3) -> Vector3:
	return T * v

## eixo no mundo de um eixo local (0 = x, 1 = z)
func axw(ax: int) -> int:
	return ax if int(b.k) % 2 == 0 else 1 - ax

func _w6(m: String) -> Array:
	return [m, m, m, m, m, m]

## caixa local girada em torno do y (para peças tortas: móveis, entulho)
func bx_rot(mats, c: Vector3, s: Vector3, ang: float, colide := true, cor := Color.WHITE) -> void:
	K.caixa(mats, T * Transform3D(Basis(Vector3.UP, ang), c), s, cor)
	if colide:
		var xf := T * Transform3D(Basis(Vector3.UP, ang), c)
		K.col(xf, s)

## retângulo r menos o buraco h (até 4 pedaços)
static func menos(r: Rect2, h: Rect2) -> Array:
	if not r.intersects(h):
		return [r]
	var out := []
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var hx0 := maxf(h.position.x, x0)
	var hx1 := minf(h.end.x, x1)
	var hz0 := maxf(h.position.y, z0)
	var hz1 := minf(h.end.y, z1)
	if hz0 > z0 + 0.001:
		out.append(Rect2(x0, z0, x1 - x0, hz0 - z0))
	if hz1 < z1 - 0.001:
		out.append(Rect2(x0, hz1, x1 - x0, z1 - hz1))
	if hx0 > x0 + 0.001:
		out.append(Rect2(x0, hz0, hx0 - x0, hz1 - hz0))
	if hx1 < x1 - 0.001:
		out.append(Rect2(hx1, hz0, x1 - hx1, hz1 - hz0))
	return out

## laje: retângulo r (x, z locais) com topo em yt, espessura e, menos os buracos
func laje(r: Rect2, yt: float, e: float, buracos: Array, mt: String, mb: String, colide := true) -> void:
	var pecas := [r]
	for h in buracos:
		var novas := []
		for p in pecas:
			novas.append_array(menos(p, h))
		pecas = novas
	for p in pecas:
		var pr := p as Rect2
		bx([mb, mb, mb, mb, mt, mb], Vector3(pr.position.x, yt - e, pr.position.y), Vector3(pr.end.x, yt, pr.end.y), colide)

# ================================================================ paredes, portas, janelas
## parede reta: ax 0 = ao longo de x (em z = pc), 1 = ao longo de z (em x = pc); de a0 a a1; altura y0..y1;
## fora: +1 / -1 = lado de fora no eixo perpendicular, 0 = parede de dentro.
## vaos: [{c, w, b (peitoril), t (topo), tipo}] com b/t relativos a y0; tipo: porta, porta_in, janela, vitrine, vao
func parede(ax: int, pc: float, a0: float, a1: float, y0: float, y1: float, esp: float, fora: int, vaos: Array, me := "", mi := "", cf := Color(-1, 0, 0)) -> void:
	if me == "":
		me = ext
	if mi == "":
		mi = inn
	if cf.r < 0.0:
		cf = c_ext
	var W := Color.WHITE
	var mats := []
	var cols := []
	if fora == 0:
		mats = _w6(mi)
		cols = [W, W, W, W, W, W]
	elif ax == 0:
		mats = [me, me, me if fora > 0 else mi, mi if fora > 0 else me, me, me]
		cols = [cf, cf, cf if fora > 0 else W, W if fora > 0 else cf, cf, cf]
	else:
		mats = [me if fora > 0 else mi, mi if fora > 0 else me, me, me, me, me]
		cols = [cf if fora > 0 else W, W if fora > 0 else cf, cf, cf, cf, cf]
	var lista := vaos.duplicate()
	lista.sort_custom(func(p, q): return float(p.c) < float(q.c))
	var cur := a0
	for v in lista:
		var o0 := maxf(float(v.c) - float(v.w) * 0.5, a0)
		var o1 := minf(float(v.c) + float(v.w) * 0.5, a1)
		if o1 <= o0 + 0.05:
			continue
		if o0 > cur + 0.004:
			_peca(ax, pc, cur, o0, y0, y1, esp, mats, cols)
		var yb := y0 + float(v.b)
		var yt := minf(y0 + float(v.t), y1)
		if yb > y0 + 0.004:
			_peca(ax, pc, o0, o1, y0, yb, esp, mats, cols)
		if yt < y1 - 0.004:
			_peca(ax, pc, o0, o1, yt, y1, esp, mats, cols)
		_abertura(ax, pc, o0, o1, yb, yt, esp, fora, v)
		cur = maxf(cur, o1)
	if a1 > cur + 0.004:
		_peca(ax, pc, cur, a1, y0, y1, esp, mats, cols)

func _peca(ax: int, pc: float, a0: float, a1: float, y0: float, y1: float, esp: float, mats: Array, cols: Array) -> void:
	if ax == 0:
		bx(mats, Vector3(a0, y0, pc - esp * 0.5), Vector3(a1, y1, pc + esp * 0.5), true, Color.WHITE, {"cols": cols})
	else:
		bx(mats, Vector3(pc - esp * 0.5, y0, a0), Vector3(pc + esp * 0.5, y1, a1), true, Color.WHITE, {"cols": cols})

## ponto local na parede: a = ao longo, y, s = afastado do plano da parede
func _pp(ax: int, pc: float, a: float, y: float, s := 0.0) -> Vector3:
	return Vector3(a, y, pc + s) if ax == 0 else Vector3(pc + s, y, a)

func _abertura(ax: int, pc: float, o0: float, o1: float, yb: float, yt: float, esp: float, fora: int, v: Dictionary) -> void:
	var tipo := String(v.tipo)
	var fr := 0.07         # moldura
	var dp := esp + 0.04   # profundidade da moldura
	var em := mold if tipo != "vitrine" else "metal_escuro"
	var cm := c_mold
	if tipo == "vao" or tipo == "nada":
		return
	# moldura: batentes e verga (sem colisão)
	_moldura(ax, pc, o0, o1, yb, yt, dp, fr, em, cm, tipo == "janela" or tipo == "vitrine")
	var cen := P(_pp(ax, pc, (o0 + o1) * 0.5, yb))
	if tipo == "porta" or tipo == "porta_in":
		var hs := 1.0 if rng.randf() < 0.5 else -1.0
		var larg := PW if tipo == "porta" else PWI
		K.porta(cen, axw(ax), larg, hs, tipo == "porta")
		conta.portas += 1
		# degrau na frente da porta de fora no térreo (chão um pouco mais baixo que o piso)
		if tipo == "porta" and absf(yb) < 0.01 and fora != 0 and not v.get("sem_degrau", false):
			var s := float(fora)
			var p0 := _pp(ax, pc, o0 - 0.25, gy - 0.3, s * esp * 0.5)
			var p1 := _pp(ax, pc, o1 + 0.25, -0.2, s * (esp * 0.5 + 0.55))
			bx(_w6("concreto"), p0, p1, true, Color(0.9, 0.88, 0.84))
	elif tipo == "janela" or tipo == "vitrine":
		var a := _pp(ax, pc, o0, yb)
		var bq := _pp(ax, pc, o1, yb)
		var c := _pp(ax, pc, o1, yt)
		var dq := _pp(ax, pc, o0, yt)
		K.vidro(P(a), P(bq), P(c), P(dq), 1 if tipo == "vitrine" else int(jan.vid))
		conta.vidros += 1
		if fora != 0:
			var s := float(fora)
			# peitoril de fora
			var p0 := _pp(ax, pc, o0 - 0.08, yb - 0.07, s * (esp * 0.5 - 0.02))
			var p1 := _pp(ax, pc, o1 + 0.08, yb, s * (esp * 0.5 + 0.07))
			bx(_w6(mold if mold != "pintura" else "concreto"), p0, p1, false, c_mold)
			# venezianas abertas na parede
			if tipo == "janela" and bool(jan.ven) and v.get("ven", true):
				var lw := (o1 - o0) * 0.5
				for lado in [-1.0, 1.0]:
					var a0v := o0 - lw if lado < 0.0 else o1
					var q0 := _pp(ax, pc, a0v, yb, s * (esp * 0.5 + 0.005))
					var q1 := _pp(ax, pc, a0v + lw, yt, s * (esp * 0.5 + 0.045))
					bx(_w6("veneziana"), q0, q1, false, c_jan, {"uvr": Rect2(0, 0, 1, 1)})

func _moldura(ax: int, pc: float, o0: float, o1: float, yb: float, yt: float, dp: float, fr: float, m: String, c: Color, baixo: bool) -> void:
	var h := dp * 0.5
	bx(_w6(m), _pp(ax, pc, o0, yb, -h), _pp(ax, pc, o0 + fr, yt, h), false, c)
	bx(_w6(m), _pp(ax, pc, o1 - fr, yb, -h), _pp(ax, pc, o1, yt, h), false, c)
	bx(_w6(m), _pp(ax, pc, o0, yt - fr, -h), _pp(ax, pc, o1, yt, h), false, c)
	if baixo:
		bx(_w6(m), _pp(ax, pc, o0, yb, -h), _pp(ax, pc, o1, yb + fr * 0.6, h), false, c)
		# travessa no meio das janelas largas
		if o1 - o0 > 1.15:
			var mc := (o0 + o1) * 0.5
			bx(_w6(m), _pp(ax, pc, mc - 0.03, yb, -0.04), _pp(ax, pc, mc + 0.03, yt, 0.04), false, c)

## posições das janelas numa parede: espaços livres entre os proibidos, distribuídas por igual
static func vagas(a0: float, a1: float, proib: Array, larg: float, passo: float, folga := 0.5) -> Array:
	var livres := [Vector2(a0, a1)]
	for pr in proib:
		var p0: float = pr.x - folga
		var p1: float = pr.y + folga
		var nv := []
		for l in livres:
			var lv := l as Vector2
			if p1 <= lv.x or p0 >= lv.y:
				nv.append(lv)
				continue
			if p0 > lv.x:
				nv.append(Vector2(lv.x, p0))
			if p1 < lv.y:
				nv.append(Vector2(p1, lv.y))
		livres = nv
	var out := []
	for l in livres:
		var lv := l as Vector2
		var L := lv.y - lv.x
		if L < larg + 0.1:
			continue
		var cnt := clampi(int(floor((L + passo - larg) / passo)), 1, 12)
		for i in cnt:
			out.append(lv.x + L * (i + 0.5) / cnt)
	return out

# ================================================================ escada, corrimão
## lance de escada maciço (degraus) de a0 até a1 no eixo ax (0 = x local), largura c0..c1, do piso y0 ao y1;
## a colisão é a cunha do map.gd (ramps.json), em coordenadas do mundo
func escada(ax: int, a0: float, a1: float, c0: float, c1: float, y0: float, y1: float, mat := "concreto", cor := Color(0.86, 0.84, 0.8)) -> void:
	var nd := maxi(2, roundi((y1 - y0) / 0.2))
	var run := (a1 - a0) / nd
	var rise := (y1 - y0) / nd
	var lo := minf(y0, gy) if y0 < 0.1 else y0
	for i in nd:
		var s0 := a0 + run * i
		var s1 := a0 + run * (i + 1)
		var top := y0 + rise * (i + 1)
		var base := lo if i < 3 or y0 < 0.1 else y0 + rise * (i - 2)
		if ax == 0:
			bx(_w6(mat), Vector3(s0, base, c0), Vector3(s1, top, c1), false, cor)
		else:
			bx(_w6(mat), Vector3(c0, base, s0), Vector3(c1, top, s1), false, cor)
	var A0: Vector3
	var A1: Vector3
	var cm := (c0 + c1) * 0.5
	if ax == 0:
		A0 = P(Vector3(a0, y0, cm))
		A1 = P(Vector3(a1, y1, cm))
	else:
		A0 = P(Vector3(cm, y0, a0))
		A1 = P(Vector3(cm, y1, a1))
	var q0: Vector3
	var q1: Vector3
	if ax == 0:
		q0 = P(Vector3(a0, y0, c0))
		q1 = P(Vector3(a1, y1, c1))
	else:
		q0 = P(Vector3(c0, y0, a0))
		q1 = P(Vector3(c1, y1, a1))
	var aw := axw(ax)
	K.rampa(minf(q0.x, q1.x), maxf(q0.x, q1.x), minf(q0.z, q1.z), maxf(q0.z, q1.z), aw,
		A0.x if aw == 0 else A0.z, A1.x if aw == 0 else A1.z, A0.y, A1.y)
	conta.escadas += 1

## guarda-corpo reto de p0 a p1 (locais, na altura do piso), altura h; colide = barra fina de colisão
func corrimao(p0: Vector3, p1: Vector3, h := 1.0, colide := true, m := "metal", c := Color(0.5, 0.5, 0.52)) -> void:
	var dv := p1 - p0
	var L := dv.length()
	if L < 0.1:
		return
	var nps := maxi(1, int(ceil(L / 1.3)))
	for i in nps + 1:
		var q := p0 + dv * (float(i) / nps)
		bx(_w6(m), q + Vector3(-0.025, 0, -0.025), q + Vector3(0.025, h, 0.025), false, c)
	var t := 0.03
	var a := p0 + Vector3(0, h - 0.04, 0)
	var e := p1 + Vector3(0, h, 0)
	bx(_w6(m), Vector3(minf(a.x, e.x) - t, a.y, minf(a.z, e.z) - t), Vector3(maxf(a.x, e.x) + t, e.y, maxf(a.z, e.z) + t), false, c)
	var mm := p0 + Vector3(0, h * 0.5, 0)
	var me := p1 + Vector3(0, h * 0.5 + 0.03, 0)
	bx(_w6(m), Vector3(minf(mm.x, me.x) - 0.015, mm.y, minf(mm.z, me.z) - 0.015), Vector3(maxf(mm.x, me.x) + 0.015, me.y, maxf(mm.z, me.z) + 0.015), false, c)
	if colide:
		_col(Vector3(minf(p0.x, p1.x) - 0.03, p0.y, minf(p0.z, p1.z) - 0.03), Vector3(maxf(p0.x, p1.x) + 0.03, p0.y + h, maxf(p0.z, p1.z) + 0.03))

# ================================================================ casa genérica
## cfg: telhado (laje | duas | meia), terraco (escada até a laje), escada_fora, vitrine, uso, placa [atlas, i],
##      torre (relógio), colunas, grade, toldo, cabine (torre de controle: último andar todo de vidro), telha
func casa(cfg: Dictionary) -> void:
	var tel := String(cfg.get("telhado", "laje"))
	var terraco := bool(cfg.get("terraco", false)) and tel == "laje"
	var vr := float(b.get("varanda", 0.0))
	var uso := String(cfg.get("uso", "casa"))
	var cab := bool(cfg.get("cabine", false))
	_base(Rect2(-hw, -hd, w, d))
	# ---- planta (igual em todos os andares)
	var lanes := 0
	if n >= 2 or terraco:
		lanes = 2 if (n >= 3 or (n >= 2 and terraco)) else 1
	var x_in0 := -hw + EP
	var x_in1 := hw - EP
	var z_in0 := -hd + EP
	var z_in1 := hd - EP
	var xs := x_in0 + 1.0
	var xe := xs + ESC_L
	if lanes > 0 and xe + 1.1 > x_in1:
		xs = x_in0 + 0.6
		xe = xs + ESC_L
	var lA := Rect2(xs, z_in0, ESC_L, ESC_W)
	var lB := Rect2(xs, z_in0 + ESC_W, ESC_L, ESC_W)
	var fundo := z_in0 + lanes * ESC_W + (1.4 if lanes > 0 else 0.0)
	var zp := lerpf(-hd, hd, 0.45 if uso != "loja" else 0.3)
	zp = maxf(zp, fundo + EPI * 0.5)
	var tem_zp := z_in1 - zp > 2.6 and zp - z_in0 > 2.2 and uso != "lanchonete" and not cab
	if not tem_zp:
		zp = z_in0 - 1.0
	var xp := rng.randf_range(-w * 0.18, w * 0.18)
	var tem_xp := w > 9.0 and uso in ["casa", "escritorio", "hotel", "banco", "quartel", "estacao"] and tem_zp
	if uso == "quartel":
		tem_xp = w > 14.0
		xp = 0.0
	# porta da frente: no meio do cômodo da frente mais largo
	var pf := 0.0
	if tem_xp:
		pf = (x_in0 + xp) * 0.5 if xp - x_in0 > x_in1 - xp else (xp + x_in1) * 0.5
	else:
		pf = rng.randf_range(-w * 0.2, w * 0.2)
	if b.has("porta_x"):
		pf = float(b.porta_x)
	# porta da parede do meio: do lado do patamar da escada
	var pzx := 0.0
	if lanes > 0:
		pzx = (xe + x_in1) * 0.5 if x_in1 - xe > 1.5 else (x_in0 + xs) * 0.5
	else:
		pzx = rng.randf_range(x_in0 + 1.0, x_in1 - 1.0)
	if tem_xp and absf(pzx - xp) < 1.0:
		pzx = xp + (1.3 if pzx > xp else -1.3)
	var bal := vr > 0.5 and n >= 2      # o telhado da varanda vira sacada no 2º andar
	var topo := n * AND
	# ---- andares
	for f in n:
		var y0 := f * AND
		var ult := f == n - 1
		var y1 := y0 + AND
		var vid_cab := cab and ult
		# paredes de fora
		var fr_v := []
		var bk_v := []
		var lf_v := []
		var rt_v := []
		var proib_f := []
		var proib_b := []
		var proib_l := []
		var proib_r := []
		if tem_xp:
			proib_f.append(Vector2(xp - 0.3, xp + 0.3))
		if tem_zp:
			proib_l.append(Vector2(zp - 0.3, zp + 0.3))
			proib_r.append(Vector2(zp - 0.3, zp + 0.3))
		if lanes > 0:
			proib_b.append(Vector2(xs - 0.4, xe + 0.4))
		if f == 0:
			if cfg.get("vitrine", false):
				# vitrine larga dos dois lados da porta
				fr_v.append({"c": pf, "w": PW, "b": 0.0, "t": PH, "tipo": "porta", "sem_degrau": vr > 0.5})
				var vw := minf(2.6, (x_in1 - x_in0) * 0.5 - 1.6)
				if vw > 1.2:
					for sgn in [-1.0, 1.0]:
						var vc: float = pf + sgn * (PW * 0.5 + 0.35 + vw * 0.5)
						if vc - vw * 0.5 > x_in0 + 0.3 and vc + vw * 0.5 < x_in1 - 0.3:
							fr_v.append({"c": vc, "w": vw, "b": 0.5, "t": 2.5, "tipo": "vitrine"})
							proib_f.append(Vector2(vc - vw * 0.5, vc + vw * 0.5))
				proib_f.append(Vector2(pf - PW * 0.5, pf + PW * 0.5))
			else:
				fr_v.append({"c": pf, "w": PW, "b": 0.0, "t": PH, "tipo": "porta", "sem_degrau": vr > 0.5})
				proib_f.append(Vector2(pf - PW * 0.5, pf + PW * 0.5))
				if uso == "quartel" or (w > 17.0 and uso != "casa"):
					var p2 := -pf if absf(pf) > 2.5 else pf + (w * 0.3 if pf < 0.0 else -w * 0.3)
					fr_v.append({"c": p2, "w": PW, "b": 0.0, "t": PH, "tipo": "porta", "sem_degrau": vr > 0.5})
					proib_f.append(Vector2(p2 - PW * 0.5, p2 + PW * 0.5))
			# porta dos fundos (fora da escada)
			if uso != "banco" and rng.randf() < 0.75:
				var cands := vagas(x_in0 + 0.4, x_in1 - 0.4, proib_b, PW, 50.0, 0.3)
				if cands.size() > 0:
					var pb: float = cands[rng.randi() % cands.size()]
					bk_v.append({"c": pb, "w": PW, "b": 0.0, "t": PH, "tipo": "porta"})
					proib_b.append(Vector2(pb - PW * 0.5, pb + PW * 0.5))
		elif bal and f == 1:
			fr_v.append({"c": pf, "w": PW, "b": 0.0, "t": PH, "tipo": "porta", "sem_degrau": true})
			proib_f.append(Vector2(pf - PW * 0.5, pf + PW * 0.5))
		# janelas
		var jw: float = jan.w
		var jb: float = jan.p
		var jt: float = minf(jan.p + jan.h, AND - LAJE - 0.25)
		if vid_cab:
			jw = 1.6
			jb = 0.9
			jt = 2.7
		var passo := jw + (1.2 if vid_cab else rng.randf_range(1.6, 2.6))
		for c in vagas(-hw + 0.4, hw - 0.4, proib_f, jw, passo, 0.6):
			fr_v.append({"c": c, "w": jw, "b": jb, "t": jt, "tipo": "janela"})
		for c in vagas(-hw + 0.4, hw - 0.4, proib_b, jw, passo, 0.6):
			bk_v.append({"c": c, "w": jw, "b": jb, "t": jt, "tipo": "janela"})
		for c in vagas(z_in0 + 0.3, z_in1 - 0.3, proib_l, jw, passo, 0.6):
			lf_v.append({"c": c, "w": jw, "b": jb, "t": jt, "tipo": "janela"})
		for c in vagas(z_in0 + 0.3, z_in1 - 0.3, proib_r, jw, passo, 0.6):
			rt_v.append({"c": c, "w": jw, "b": jb, "t": jt, "tipo": "janela"})
		parede(0, hd - EP * 0.5, -hw, hw, y0, y1, EP, 1, fr_v)
		parede(0, -hd + EP * 0.5, -hw, hw, y0, y1, EP, -1, bk_v)
		parede(1, -hw + EP * 0.5, -hd + EP, hd - EP, y0, y1, EP, -1, lf_v)
		parede(1, hw - EP * 0.5, -hd + EP, hd - EP, y0, y1, EP, 1, rt_v)
		# paredes de dentro (com portas)
		K.alvo = "inte"
		if tem_zp:
			parede(0, zp, x_in0, x_in1, y0, y1 - LAJE, EPI, 0, [{"c": pzx, "w": PWI, "b": 0.0, "t": PH, "tipo": "porta_in"}])
			ocup.append([f, Rect2(pzx - 0.8, zp - 1.2, 1.6, 2.4)])
		if tem_xp:
			var zc := (zp + EPI * 0.5 + z_in1) * 0.5
			if z_in1 - zp > 2.6:
				parede(1, xp, zp + EPI * 0.5, z_in1, y0, y1 - LAJE, EPI, 0, [{"c": zc, "w": PWI, "b": 0.0, "t": PH, "tipo": "porta_in"}])
				ocup.append([f, Rect2(xp - 1.2, zc - 0.8, 2.4, 1.6)])
		K.alvo = "pred"
		ocup.append([f, Rect2(pf - 0.9, z_in1 - 1.4, 1.8, 1.4)])
		# escada deste andar para o de cima (faixa A sobe para +x; B desce para -x)
		var sobe := (f < n - 1) or (terraco and ult)
		if lanes > 0 and sobe:
			var lane_b := (f % 2) == 1
			var r := lB if lane_b else lA
			if lane_b:
				escada(0, r.end.x, r.position.x, r.position.y, r.end.y, y0, y1)
			else:
				escada(0, r.position.x, r.end.x, r.position.y, r.end.y, y0, y1)
			ocup.append([f, r.grow_individual(0.9, 0.0, 0.9, 0.3)])
		# laje de cima (piso do andar de cima ou laje do telhado) com o buraco da escada que chega nela
		var bur := []
		if lanes > 0 and sobe:
			var chega_b := (f % 2) == 1
			bur.append(lB if chega_b else lA)
		var mt := piso if not ult else (laje_m if tel == "laje" else teto)
		laje(Rect2(x_in0, z_in0, x_in1 - x_in0, z_in1 - z_in0), y1, LAJE, bur, mt, teto)
		# guarda-corpo em volta do buraco (no andar de cima)
		if bur.size() > 0:
			var h := bur[0] as Rect2
			var lb := (f % 2) == 1
			var yy := y1
			corrimao(Vector3(h.position.x, yy, h.end.y), Vector3(h.end.x, yy, h.end.y))
			if lb:
				corrimao(Vector3(h.end.x, yy, h.position.y), Vector3(h.end.x, yy, h.end.y))
				corrimao(Vector3(h.position.x, yy, h.position.y), Vector3(h.end.x, yy, h.position.y), 1.0, false)
			else:
				corrimao(Vector3(h.position.x, yy, h.position.y), Vector3(h.position.x, yy, h.end.y))
			ocup.append([f + 1, h.grow_individual(0.4, 0.2, 0.4, 0.4)])
		# cômodos (móveis e loot)
		var andar_uso := uso
		if uso == "loja" and f > 0:
			andar_uso = "casa"
		if tem_zp:
			quartos.append([f, Rect2(x_in0, z_in0, x_in1 - x_in0, zp - EPI * 0.5 - z_in0), "fundo_" + andar_uso])
			if tem_xp:
				quartos.append([f, Rect2(x_in0, zp + EPI * 0.5, xp - EPI * 0.5 - x_in0, z_in1 - zp - EPI * 0.5), andar_uso])
				quartos.append([f, Rect2(xp + EPI * 0.5, zp + EPI * 0.5, x_in1 - xp - EPI * 0.5, z_in1 - zp - EPI * 0.5), andar_uso])
			else:
				quartos.append([f, Rect2(x_in0, zp + EPI * 0.5, x_in1 - x_in0, z_in1 - zp - EPI * 0.5), andar_uso])
		else:
			quartos.append([f, Rect2(x_in0, z_in0, x_in1 - x_in0, z_in1 - z_in0), andar_uso])
	# ---- telhado
	match tel:
		"laje":
			_parapeito(topo, terraco and lanes > 0, lA if (n % 2) == 1 else lB, cfg)
		"duas":
			telhado_duas(topo, String(cfg.get("telha", "telha" if ext != "zinco" else "zinco")), 0.45, rng.randf_range(22.0, 30.0))
		"meia":
			telhado_meia(topo, "zinco", 0.35, 10.0)
	if b.has("escada_fora") and tel == "laje":
		_escada_fora(topo)
	if vr > 0.5:
		varanda(vr, bal, cfg)
	if cfg.has("placa"):
		var pl: Array = cfg.placa
		_placa(String(pl[0]), int(pl[1]), topo, tel, vr)
	if cfg.get("torre", false):
		_torre_relogio(topo)
	if cfg.get("toldo", false):
		_toldo()
	if tel == "laje" and not terraco and rng.randf() < 0.35:
		_caixa_dagua_telhado(topo)
	_mobilia()

## alicerce + piso térreo (o topo é o piso)
func _base(r: Rect2) -> void:
	var bm := "pedra" if ext == "adobe" else "concreto"
	bx([bm, bm, bm, bm, piso, bm], Vector3(r.position.x, gy - 0.6, r.position.y), Vector3(r.end.x, 0.0, r.end.y), true, Color(0.85, 0.82, 0.78) if bm == "concreto" else Color.WHITE)

## parapeito em volta da laje + vigas de madeira saindo (adobe) + buraco da escada do terraço com guarda-corpo
func _parapeito(topo: float, terraco: bool, lane: Rect2, cfg: Dictionary) -> void:
	var y0 := topo
	var y1 := topo + PARA
	var vf := []
	var vl := []
	if b.has("escada_fora"):
		# vão no parapeito da lateral direita onde a escada de fora chega
		vl.append({"c": hd - EP - 0.9, "w": 1.3, "b": 0.0, "t": PARA + 0.1, "tipo": "vao"})
	var me := ext
	var cf := c_ext
	parede(0, hd - EP * 0.5, -hw, hw, y0, y1, EP, 1, vf, me, me)
	parede(0, -hd + EP * 0.5, -hw, hw, y0, y1, EP, -1, [], me, me)
	parede(1, -hw + EP * 0.5, -hd + EP, hd - EP, y0, y1, EP, -1, [], me, me)
	parede(1, hw - EP * 0.5, -hd + EP, hd - EP, y0, y1, EP, 1, vl, me, me)
	# capa do parapeito
	var cm := "concreto" if ext != "adobe" else "adobe"
	var cc := Color(0.92, 0.9, 0.86) if ext != "adobe" else c_ext * 0.92
	var o := 0.05
	bx(_w6(cm), Vector3(-hw - o, y1, hd - EP - o), Vector3(hw + o, y1 + 0.08, hd + o), false, cc)
	bx(_w6(cm), Vector3(-hw - o, y1, -hd - o), Vector3(hw + o, y1 + 0.08, -hd + EP + o), false, cc)
	bx(_w6(cm), Vector3(-hw - o, y1, -hd + EP + o), Vector3(-hw + EP + o, y1 + 0.08, hd - EP - o), false, cc)
	if not b.has("escada_fora"):
		bx(_w6(cm), Vector3(hw - EP - o, y1, -hd + EP + o), Vector3(hw + o, y1 + 0.08, hd - EP - o), false, cc)
	# cornija entre os andares (reboco e concreto)
	if ext == "reboco" or ext == "concreto":
		for f in range(1, n + 1):
			var yy := f * AND - 0.12
			bx(_w6("concreto"), Vector3(-hw - 0.06, yy, hd), Vector3(hw + 0.06, yy + 0.14, hd + 0.08), false, Color(0.93, 0.91, 0.87))
	# vigas de madeira (adobe)
	if ext == "adobe":
		var nv := int(floor((w - 1.0) / 1.1))
		for i in nv:
			var xv := -hw + 0.5 + (w - 1.0) * (i + 0.5) / nv
			for s in [1.0, -1.0]:
				var zf: float = s * hd
				bx(_w6("madeira_escura"), Vector3(xv - 0.09, topo - 0.32, zf - s * 0.05), Vector3(xv + 0.09, topo - 0.14, zf + s * 0.38), false)
	# buraco da escada que chega na laje: guarda-corpo
	if terraco:
		var h := lane
		var yy := topo
		corrimao(Vector3(h.position.x, yy, h.end.y), Vector3(h.end.x, yy, h.end.y))
		if (n % 2) == 0:
			corrimao(Vector3(h.end.x, yy, h.position.y), Vector3(h.end.x, yy, h.end.y))
			corrimao(Vector3(h.position.x, yy, h.position.y), Vector3(h.end.x, yy, h.position.y), 1.0, false)
		else:
			corrimao(Vector3(h.position.x, yy, h.position.y), Vector3(h.position.x, yy, h.end.y))
		_loot(Vector3(h.end.x + 1.2, topo, h.end.y + 1.5))

## escada de fora encostada na parede direita, subindo da frente para os fundos até a laje
func _escada_fora(topo: float) -> void:
	var x0 := hw + 0.05
	var x1 := hw + 1.15
	var za := hd - EP - 0.9 + 0.65
	var z0 := za - ESC_L * (topo / AND)
	# sobe de trás (z0, chão) para a frente (za, laje)? Melhor: sobe dos fundos para a frente, chegando no vão
	escada(1, z0, za, x0, x1, 0.0, topo, "concreto", Color(0.88, 0.86, 0.82))
	# patamar na chegada (em cima da parede) e guarda-corpo do lado de fora
	bx(_w6("concreto"), Vector3(hw - EP, topo - 0.2, za), Vector3(x1, topo, za + 1.0), true, Color(0.88, 0.86, 0.82))
	corrimao(Vector3(x1, 0.0, z0 + 0.3), Vector3(x1, topo, za), 1.0, false)
	corrimao(Vector3(x1, topo, za), Vector3(x1, topo, za + 1.0))

## varanda na frente (deque, colunas e telhado); bal = telhado vira sacada do 2º andar com guarda-corpo
func varanda(vr: float, bal: bool, cfg: Dictionary) -> void:
	var z0 := hd
	var z1 := hd + vr
	var deck := "piso_madeira" if ext == "madeira" or ext == "adobe" else ("ceramica" if ext != "concreto" else "concreto")
	var dk := Color(0.92, 0.9, 0.86)
	bx(["concreto", "concreto", "concreto", "concreto", deck, "concreto"], Vector3(-hw, gy - 0.4, z0), Vector3(hw, 0.0, z1), true, dk)
	# degrau na frente toda
	bx(_w6("concreto"), Vector3(-hw + 0.3, gy - 0.3, z1), Vector3(hw - 0.3, -0.2, z1 + 0.45), true, Color(0.86, 0.84, 0.8))
	_loot(Vector3(rng.randf_range(-hw + 1.0, hw - 1.0), 0.0, (z0 + z1) * 0.5))
	# colunas
	var col_m := "madeira_escura" if ext == "madeira" or ext == "adobe" else "concreto"
	var col_c := Color.WHITE if col_m != "concreto" else Color(0.95, 0.93, 0.9)
	var grosso := 0.3 if cfg.get("colunas", false) else 0.18
	var ncol := maxi(2, int(ceil(w / 3.2)) + 1)
	var yt := AND - LAJE
	var ypost := yt if (bal or ext == "adobe") else AND - 0.32
	for i in ncol:
		var xc := lerpf(-hw + 0.25, hw - 0.25, float(i) / (ncol - 1))
		bx(_w6(col_m), Vector3(xc - grosso * 0.5, 0.0, z1 - 0.25 - grosso * 0.5), Vector3(xc + grosso * 0.5, ypost, z1 - 0.25 + grosso * 0.5), true, col_c)
	# telhado da varanda
	if bal:
		laje(Rect2(-hw, z0, w, vr), AND, LAJE, [], piso if piso != "concreto" else "ceramica", teto)
		bx(_w6(ext), Vector3(-hw, AND - LAJE - 0.25, z1 - 0.12), Vector3(hw, AND, z1), true, c_ext)
		var yy := AND
		corrimao(Vector3(-hw + 0.1, yy, z1 - 0.1), Vector3(hw - 0.1, yy, z1 - 0.1))
		corrimao(Vector3(-hw + 0.1, yy, z0 + 0.1), Vector3(-hw + 0.1, yy, z1 - 0.1))
		corrimao(Vector3(hw - 0.1, yy, z0 + 0.1), Vector3(hw - 0.1, yy, z1 - 0.1))
		_loot(Vector3(rng.randf_range(-hw + 1.0, hw - 1.0), AND, (z0 + z1) * 0.5))
	else:
		var tm := "zinco" if ext == "zinco" or ext == "madeira" else "telha"
		if ext == "adobe":
			# ramada de madeira (vigas + tábuas)
			bx(_w6("madeira_escura"), Vector3(-hw - 0.1, yt, z1 - 0.4), Vector3(hw + 0.1, yt + 0.22, z1 - 0.1), true)
			var nv := int(floor(w / 0.6))
			for i in nv:
				var xv := -hw + w * (i + 0.5) / nv
				bx(_w6("madeira_escura"), Vector3(xv - 0.06, yt + 0.22, z0), Vector3(xv + 0.06, yt + 0.34, z1 + 0.15), false)
			bx(_w6("madeira"), Vector3(-hw - 0.1, yt + 0.34, z0), Vector3(hw + 0.1, yt + 0.4, z1 + 0.15), true, Color(0.8, 0.74, 0.66))
		else:
			_plano_telhado(Vector3(-hw - 0.15, AND - 0.05, z0), Vector3(hw + 0.15, AND - 0.05, z0), Vector3(hw + 0.15, yt - 0.15, z1 + 0.3), Vector3(-hw - 0.15, yt - 0.15, z1 + 0.3), tm, 0.08)

## placa na fachada (atlas "placas"/"placas2", faixa i)
func _placa(atlas: String, i: int, topo: float, tel: String, vr: float) -> void:
	var h := 0.85
	var lg := minf(w - 1.0, h * 7.0)
	var y0 := topo + 0.05 if tel == "laje" else AND - 0.95
	var z := hd + 0.02
	if vr > 0.5 and n == 1:
		# em cima do telhado da varanda, na beirada
		y0 = AND - 0.05
		z = hd + vr - 0.2
	var uv := Rect2(0, i / 8.0 + 0.004, 1, 1.0 / 8.0 - 0.008)
	bx(["metal_escuro", "metal_escuro", atlas, "metal_escuro", "metal_escuro", "metal_escuro"], Vector3(-lg * 0.5, y0, z), Vector3(lg * 0.5, y0 + h, z + 0.08), false, Color.WHITE, {"uvr": uv})

## torre do relógio no meio da laje (prefeitura)
func _torre_relogio(topo: float) -> void:
	var s := 1.6
	var y0 := topo
	var y1 := topo + 4.2
	bx(_w6(ext), Vector3(-s, y0, -s), Vector3(s, y1, s), true, c_ext)
	bx(_w6("concreto"), Vector3(-s - 0.15, y1, -s - 0.15), Vector3(s + 0.15, y1 + 0.2, s + 0.15), true, Color(0.93, 0.91, 0.87))
	# telhado em pirâmide
	var top := Vector3(0, y1 + 2.0, 0)
	var c := [Vector3(-s - 0.15, y1 + 0.2, -s - 0.15), Vector3(s + 0.15, y1 + 0.2, -s - 0.15), Vector3(s + 0.15, y1 + 0.2, s + 0.15), Vector3(-s - 0.15, y1 + 0.2, s + 0.15)]
	for i in 4:
		var a: Vector3 = c[i]
		var e: Vector3 = c[(i + 1) % 4]
		var nn := ((e - a).cross(top - a)).normalized()
		if nn.y < 0.0:
			nn = -nn
		K.tri_w("telha", P(a), P(e), P(top), (T.basis * nn).normalized())
	# relógio (disco claro) na frente e atrás
	for sg in [1.0, -1.0]:
		var zc: float = sg * (s + 0.02)
		bx(_w6("pintura"), Vector3(-0.7, y1 - 2.1, zc - 0.02), Vector3(0.7, y1 - 0.7, zc + 0.02), false, Color(0.96, 0.95, 0.9))
		bx(_w6("metal_escuro"), Vector3(-0.04, y1 - 1.45, zc - 0.04 * sg), Vector3(0.04, y1 - 0.85, zc + 0.04 * sg), false)
		bx(_w6("metal_escuro"), Vector3(-0.04, y1 - 1.45, zc - 0.04 * sg), Vector3(0.4, y1 - 1.37, zc + 0.04 * sg), false)

func _toldo() -> void:
	var z0 := hd
	var z1 := hd + 1.6
	_plano_telhado(Vector3(-hw + 0.5, 2.9, z0), Vector3(hw - 0.5, 2.9, z0), Vector3(hw - 0.5, 2.45, z1), Vector3(-hw + 0.5, 2.45, z1), "lona", 0.04, false)

func _caixa_dagua_telhado(topo: float) -> void:
	var x := rng.randf_range(-hw + 1.5, hw - 1.5)
	var z := rng.randf_range(-hd + 1.5, hd - 1.5)
	var c := Vector3(x, topo, z)
	for dx in [-0.6, 0.6]:
		for dz in [-0.6, 0.6]:
			bx(_w6("metal_escuro"), c + Vector3(dx - 0.04, 0, dz - 0.04), c + Vector3(dx + 0.04, 0.9, dz + 0.04), false)
	K.alvo = "pred"
	K.cilindro("plastico", P(c + Vector3(0, 0.9, 0)), 0.75, 1.1, 12, Color(0.2, 0.36, 0.52))
	_col(c + Vector3(-0.75, 0, -0.75), c + Vector3(0.75, 2.0, 0.75))

# ================================================================ telhados inclinados
## plano de telhado com espessura (4 cantos em volta, o de cima é a face de cima); colide = triângulos de colisão
func _plano_telhado(a: Vector3, bq: Vector3, c: Vector3, dq: Vector3, m: String, esp: float, colide := true) -> void:
	var nl := (bq - a).cross(dq - a).normalized()
	if nl.y < 0.0:
		nl = -nl
	var nw := (T.basis * nl).normalized()
	var A := P(a)
	var B := P(bq)
	var C := P(c)
	var D := P(dq)
	K.face_n(m, A, B, C, D, nw)
	var dn := -nl * esp
	var A2 := P(a + dn)
	var B2 := P(bq + dn)
	var C2 := P(c + dn)
	var D2 := P(dq + dn)
	K.face_n("madeira" if m != "zinco" and m != "lona" else m, A2, B2, C2, D2, -nw, Color(0.75, 0.7, 0.64))
	# beiradas
	var pts := [[A, B, B2, A2], [B, C, C2, B2], [C, D, D2, C2], [D, A, A2, D2]]
	for q in pts:
		var e: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]).normalized()
		var mid: Vector3 = (q[0] + q[1]) * 0.5
		var cen := (A + B + C + D) * 0.25
		if e.dot(mid - cen) < 0.0:
			e = -e
		K.face_n("madeira_escura" if m != "zinco" and m != "lona" else m, q[0], q[1], q[2], q[3], e)
	if colide:
		K.col_quad(A, B, C, D)

## duas águas: cumeeira ao longo de x, beiral ov, inclinação ang (graus); oitões com a parede de fora
func telhado_duas(topo: float, m: String, ov: float, ang: float) -> void:
	var t := tan(deg_to_rad(ang))
	var yr := topo + hd * t
	var ye := topo - ov * t
	var x0 := -hw - ov
	var x1 := hw + ov
	# laje fechando o sótão (forro)
	laje(Rect2(-hw + EP, -hd + EP, w - 2 * EP, d - 2 * EP), topo, LAJE, [], teto, teto)
	_plano_telhado(Vector3(x0, ye, hd + ov), Vector3(x1, ye, hd + ov), Vector3(x1, yr, 0.0), Vector3(x0, yr, 0.0), m, 0.12)
	_plano_telhado(Vector3(x1, ye, -hd - ov), Vector3(x0, ye, -hd - ov), Vector3(x0, yr, 0.0), Vector3(x1, yr, 0.0), m, 0.12)
	# cumeeira
	bx(_w6(m if m == "zinco" else "telha"), Vector3(x0, yr - 0.05, -0.15), Vector3(x1, yr + 0.08, 0.15), false, Color(0.85, 0.8, 0.78))
	# oitões (triângulos dos lados), por fora e por dentro
	for s in [-1.0, 1.0]:
		var xo: float = s * hw
		var xi: float = s * (hw - EP)
		var a := Vector3(xo, topo, -hd)
		var bq := Vector3(xo, topo, hd)
		var c := Vector3(xo, yr, 0.0)
		var nw := (T.basis * Vector3(s, 0, 0)).normalized()
		K.tri_w(ext, P(a), P(bq), P(c), nw, c_ext)
		K.tri_w(inn, P(Vector3(xi, topo, -hd + EP)), P(Vector3(xi, topo, hd - EP)), P(Vector3(xi, yr - EP * t, 0.0)), -nw)
		K.col_tri(P(a), P(bq), P(c))

## meia-água: cai da frente (alta) para os fundos
func telhado_meia(topo: float, m: String, ov: float, ang: float) -> void:
	var t := tan(deg_to_rad(ang))
	var yf := topo + d * t
	laje(Rect2(-hw + EP, -hd + EP, w - 2 * EP, d - 2 * EP), topo, LAJE, [], teto, teto)
	_plano_telhado(Vector3(-hw - ov, yf + ov * t, hd + ov), Vector3(hw + ov, yf + ov * t, hd + ov), Vector3(hw + ov, topo - ov * t, -hd - ov), Vector3(-hw - ov, topo - ov * t, -hd - ov), m, 0.08)
	# paredes da frente sobem até o telhado; laterais em triângulo
	bx([ext, ext, ext, inn, ext, ext], Vector3(-hw, topo, hd - EP), Vector3(hw, yf, hd), true, Color.WHITE, {"cols": [c_ext, c_ext, c_ext, Color.WHITE, c_ext, c_ext]})
	for s in [-1.0, 1.0]:
		var xo: float = s * hw
		var nw := (T.basis * Vector3(s, 0, 0)).normalized()
		K.tri_w(ext, P(Vector3(xo, topo, -hd)), P(Vector3(xo, topo, hd - EP)), P(Vector3(xo, yf, hd - EP)), nw, c_ext)
		K.col_tri(P(Vector3(xo, topo, -hd)), P(Vector3(xo, topo, hd - EP)), P(Vector3(xo, yf, hd - EP)))

# ================================================================ móveis e loot
func _loot(p: Vector3) -> void:
	K.ponto_loot(P(p + Vector3(0, 0.05, 0)))
	conta.loot += 1

func _livre(f: int, r: Rect2) -> bool:
	for o in ocup:
		if int(o[0]) == f and (o[1] as Rect2).intersects(r):
			return false
	return true

func _mobilia() -> void:
	K.alvo = "inte"
	for q in quartos:
		var f: int = q[0]
		var r: Rect2 = q[1]
		var uso: String = q[2]
		var y := f * AND
		if r.size.x < 1.6 or r.size.y < 1.6:
			continue
		var itens := _itens(uso, r)
		for it in itens:
			_poe(f, r, y, it)
		# loot: ~1 ponto a cada 11 m² (pelo menos 1)
		var area := r.size.x * r.size.y
		var nl := maxi(1, int(round(area / 11.0)))
		var feitos := 0
		var tent := 0
		while feitos < nl and tent < 40:
			tent += 1
			var px := rng.randf_range(r.position.x + 0.5, r.end.x - 0.5)
			var pz := rng.randf_range(r.position.y + 0.5, r.end.y - 0.5)
			var lr := Rect2(px - 0.35, pz - 0.35, 0.7, 0.7)
			if not _livre(f, lr):
				continue
			_loot(Vector3(px, y, pz))
			ocup.append([f, lr])
			feitos += 1
	K.alvo = "pred"

## lista de móveis por uso do cômodo: [tipo, largura, fundo, altura]
func _itens(uso: String, r: Rect2) -> Array:
	var L := []
	var area := r.size.x * r.size.y
	match uso:
		"casa", "fundo_casa":
			if rng.randf() < 0.6:
				L.append(["cama", 1.0, 2.0, 0.55])
			if rng.randf() < 0.7:
				L.append(["mesa", 1.4, 0.8, 0.76])
			if rng.randf() < 0.6:
				L.append(["armario", 1.1, 0.55, 1.9])
			if rng.randf() < 0.5:
				L.append(["sofa", 1.9, 0.85, 0.8])
			if uso == "fundo_casa":
				L.append(["balcao", minf(2.4, r.size.x * 0.4), 0.6, 0.92])
		"loja", "fundo_loja", "lanchonete", "fundo_lanchonete":
			var ng := clampi(int(area / 14.0), 1, 4)
			for i in ng:
				L.append(["gondola", 2.2, 0.7, 1.5])
			L.append(["balcao", 2.6, 0.7, 1.0])
			if uso.ends_with("lanchonete"):
				L.append(["mesa", 1.2, 0.8, 0.76])
				L.append(["mesa", 1.2, 0.8, 0.76])
		"escritorio", "fundo_escritorio", "estacao", "fundo_estacao":
			L.append(["mesa", 1.6, 0.8, 0.76])
			if rng.randf() < 0.7:
				L.append(["mesa", 1.6, 0.8, 0.76])
			L.append(["arquivo", 0.6, 0.6, 1.4])
			if rng.randf() < 0.5:
				L.append(["armario", 1.1, 0.55, 1.9])
		"hotel", "fundo_hotel":
			L.append(["cama", 1.4, 2.0, 0.55])
			if area > 14.0:
				L.append(["cama", 1.0, 2.0, 0.55])
			L.append(["armario", 1.1, 0.55, 1.9])
		"banco", "fundo_banco":
			if uso == "fundo_banco":
				L.append(["cofre", 1.6, 1.0, 2.0])
			else:
				L.append(["balcao", minf(5.0, r.size.x - 1.0), 0.7, 1.1])
				L.append(["mesa", 1.4, 0.8, 0.76])
		"quartel", "fundo_quartel":
			var nb := clampi(int(r.size.x / 1.5), 1, 8)
			for i in nb:
				L.append(["beliche", 0.95, 2.0, 1.7])
			L.append(["armario", 1.1, 0.55, 1.9])
		"galpao":
			for i in clampi(int(area / 25.0), 2, 8):
				L.append(["caixas", 1.2, 1.2, 1.2])
			L.append(["barril", 0.7, 0.7, 0.95])
			L.append(["barril", 0.7, 0.7, 0.95])
	return L

## põe um móvel encostado numa parede do cômodo (tenta lugares até caber)
func _poe(f: int, r: Rect2, y: float, it: Array) -> void:
	var tp: String = it[0]
	var lw: float = it[1]
	var fd: float = it[2]
	var h: float = it[3]
	for tent in 18:
		var lado := rng.randi() % 4
		var gw := lw
		var gd := fd
		var cx := 0.0
		var cz := 0.0
		match lado:
			0:
				cx = rng.randf_range(r.position.x + gw * 0.5 + 0.05, r.end.x - gw * 0.5 - 0.05)
				cz = r.position.y + gd * 0.5 + 0.05
			1:
				cx = rng.randf_range(r.position.x + gw * 0.5 + 0.05, r.end.x - gw * 0.5 - 0.05)
				cz = r.end.y - gd * 0.5 - 0.05
			2:
				gw = fd
				gd = lw
				cx = r.position.x + gw * 0.5 + 0.05
				cz = rng.randf_range(r.position.y + gd * 0.5 + 0.05, r.end.y - gd * 0.5 - 0.05)
			3:
				gw = fd
				gd = lw
				cx = r.end.x - gw * 0.5 - 0.05
				cz = rng.randf_range(r.position.y + gd * 0.5 + 0.05, r.end.y - gd * 0.5 - 0.05)
		if tp == "mesa" or tp == "caixas" or tp == "barril":
			# mesa no meio também
			if rng.randf() < 0.5:
				cx = rng.randf_range(r.position.x + gw * 0.5 + 0.6, r.end.x - gw * 0.5 - 0.6) if r.size.x > gw + 1.3 else cx
				cz = rng.randf_range(r.position.y + gd * 0.5 + 0.6, r.end.y - gd * 0.5 - 0.6) if r.size.y > gd + 1.3 else cz
		var rr := Rect2(cx - gw * 0.5, cz - gd * 0.5, gw, gd)
		if rr.position.x < r.position.x - 0.01 or rr.end.x > r.end.x + 0.01 or rr.position.y < r.position.y - 0.01 or rr.end.y > r.end.y + 0.01:
			continue
		if not _livre(f, rr.grow(0.15)):
			continue
		ocup.append([f, rr.grow(0.25)])
		_movel(tp, Vector3(cx, y, cz), Vector2(gw, gd), h, lado)
		return

func _movel(tp: String, c: Vector3, s: Vector2, h: float, lado: int) -> void:
	var lo := Vector3(c.x - s.x * 0.5, c.y, c.z - s.y * 0.5)
	var hi := Vector3(c.x + s.x * 0.5, c.y + h, c.z + s.y * 0.5)
	match tp:
		"mesa":
			bx(_w6("piso_madeira"), Vector3(lo.x, hi.y - 0.05, lo.z), hi, false, Color(0.8, 0.66, 0.5))
			for dx in [0.06, s.x - 0.12]:
				for dz in [0.06, s.y - 0.12]:
					bx(_w6("madeira_escura"), Vector3(lo.x + dx, lo.y, lo.z + dz), Vector3(lo.x + dx + 0.06, hi.y - 0.05, lo.z + dz + 0.06), false)
			_col(lo, hi)
			# cadeiras
			for sg in [-1.0, 1.0]:
				var cc := Vector3(c.x + sg * (s.x * 0.5 + 0.3), c.y, c.z) if s.x < s.y else Vector3(c.x, c.y, c.z + sg * (s.y * 0.5 + 0.3))
				bx(_w6("madeira_escura"), cc + Vector3(-0.22, 0.42, -0.22), cc + Vector3(0.22, 0.47, 0.22), false)
				bx(_w6("madeira_escura"), cc + Vector3(-0.2, 0.0, -0.2), cc + Vector3(-0.15, 0.42, -0.15), false)
				bx(_w6("madeira_escura"), cc + Vector3(0.15, 0.0, 0.15), cc + Vector3(0.2, 0.42, 0.2), false)
				bx(_w6("madeira_escura"), cc + Vector3(-0.2, 0.0, 0.15), cc + Vector3(-0.15, 0.42, 0.2), false)
				bx(_w6("madeira_escura"), cc + Vector3(0.15, 0.0, -0.2), cc + Vector3(0.2, 0.42, -0.15), false)
		"cama", "beliche":
			bx(_w6("madeira_escura"), lo, Vector3(hi.x, lo.y + 0.32, hi.z), true)
			bx(_w6("tecido"), Vector3(lo.x + 0.04, lo.y + 0.32, lo.z + 0.04), Vector3(hi.x - 0.04, lo.y + 0.52, hi.z - 0.04), false, Color(0.82, 0.84, 0.88) if tp == "cama" else Color(0.5, 0.54, 0.42))
			if tp == "beliche":
				bx(_w6("metal_escuro"), Vector3(lo.x, lo.y + 1.2, lo.z), Vector3(hi.x, lo.y + 1.32, hi.z), true)
				bx(_w6("tecido"), Vector3(lo.x + 0.04, lo.y + 1.32, lo.z + 0.04), Vector3(hi.x - 0.04, lo.y + 1.48, hi.z - 0.04), false, Color(0.5, 0.54, 0.42))
				for dx in [0.0, s.x - 0.05]:
					for dz in [0.0, s.y - 0.05]:
						bx(_w6("metal_escuro"), Vector3(lo.x + dx, lo.y, lo.z + dz), Vector3(lo.x + dx + 0.05, lo.y + 1.7, lo.z + dz + 0.05), false)
		"armario", "arquivo", "cofre":
			var m := "madeira" if tp == "armario" else "metal"
			var cc := Color(0.7, 0.6, 0.5) if tp == "armario" else (Color(0.45, 0.5, 0.48) if tp == "arquivo" else Color(0.3, 0.32, 0.34))
			bx(_w6(m), lo, hi, true, cc)
		"sofa":
			bx(_w6("tecido"), lo, Vector3(hi.x, lo.y + 0.45, hi.z), true, Color(0.55, 0.36, 0.3))
			var enc := 0.22
			match lado:
				0:
					bx(_w6("tecido"), lo, Vector3(hi.x, hi.y, lo.z + enc), false, Color(0.5, 0.33, 0.28))
				1:
					bx(_w6("tecido"), Vector3(lo.x, lo.y, hi.z - enc), hi, false, Color(0.5, 0.33, 0.28))
				2:
					bx(_w6("tecido"), lo, Vector3(lo.x + enc, hi.y, hi.z), false, Color(0.5, 0.33, 0.28))
				3:
					bx(_w6("tecido"), Vector3(hi.x - enc, lo.y, lo.z), hi, false, Color(0.5, 0.33, 0.28))
		"balcao":
			bx(["madeira", "madeira", "madeira", "madeira", "pintura", "madeira"], lo, hi, true, Color(0.75, 0.62, 0.5))
		"gondola":
			bx(_w6("metal"), lo, Vector3(hi.x, lo.y + 0.1, hi.z), true, Color(0.7, 0.7, 0.68))
			bx(_w6("metal"), Vector3(c.x - 0.04, lo.y, lo.z) if s.x < s.y else Vector3(lo.x, lo.y, c.z - 0.04), Vector3(c.x + 0.04, hi.y, hi.z) if s.x < s.y else Vector3(hi.x, hi.y, c.z + 0.04), true, Color(0.75, 0.76, 0.74))
			for yy in [0.45, 0.9, 1.35]:
				bx(_w6("metal"), Vector3(lo.x, lo.y + yy, lo.z), Vector3(hi.x, lo.y + yy + 0.04, hi.z), false, Color(0.8, 0.8, 0.78))
				# produtos (caixinhas coloridas)
				var nprod := int(maxf(s.x, s.y) / 0.35)
				for i in nprod:
					var t := (i + 0.5) / nprod
					var pc := Vector3(lerpf(lo.x, hi.x, t), lo.y + yy + 0.04, c.z) if s.x >= s.y else Vector3(c.x, lo.y + yy + 0.04, lerpf(lo.z, hi.z, t))
					var cor := Color.from_hsv(rng.randf(), 0.55, 0.8)
					var sz := Vector3(0.22, rng.randf_range(0.18, 0.32), 0.5) if s.x >= s.y else Vector3(0.5, rng.randf_range(0.18, 0.32), 0.22)
					bx(_w6("plastico"), pc - Vector3(sz.x * 0.5, 0, sz.z * 0.5), pc + Vector3(sz.x * 0.5, sz.y, sz.z * 0.5), false, cor)
		"caixas":
			var nstack := 1 + rng.randi() % 2
			for k in nstack:
				var off := Vector3(rng.randf_range(-0.08, 0.08), k * 1.0, rng.randf_range(-0.08, 0.08))
				bx(_w6("madeira"), lo + off, Vector3(hi.x, lo.y + 1.0, hi.z) + off, true, Color(0.85, 0.72, 0.55))
		"barril":
			K.cilindro("ferrugem", P(c), 0.32, 0.95, 10, Color(0.8, 0.5, 0.35))
			_col(c + Vector3(-0.3, 0, -0.3), c + Vector3(0.3, 0.95, 0.3))

# ================================================================ motel (quartos com porta para o corredor de fora)
func motel() -> void:
	var vr := float(b.get("varanda", 2.4))
	_base(Rect2(-hw, -hd, w, d))
	var nq := maxi(3, int(round(w / 5.5)))
	var qw := (w - 2 * EP) / nq
	var x_in0 := -hw + EP
	var x_in1 := hw - EP
	var z_in0 := -hd + EP
	var z_in1 := hd - EP
	for f in n:
		var y0 := f * AND
		var y1 := y0 + AND
		var fr := []
		for i in nq:
			var xc := x_in0 + qw * (i + 0.5)
			fr.append({"c": xc - qw * 0.22, "w": PW, "b": 0.0, "t": PH, "tipo": "porta", "sem_degrau": true})
			fr.append({"c": xc + qw * 0.2, "w": 1.2, "b": 1.0, "t": 2.2, "tipo": "janela", "ven": false})
		var bk := []
		for i in nq:
			bk.append({"c": x_in0 + qw * (i + 0.5), "w": 0.7, "b": 1.6, "t": 2.3, "tipo": "janela"})
		parede(0, hd - EP * 0.5, -hw, hw, y0, y1, EP, 1, fr)
		parede(0, -hd + EP * 0.5, -hw, hw, y0, y1, EP, -1, bk)
		parede(1, -hw + EP * 0.5, -hd + EP, hd - EP, y0, y1, EP, -1, [])
		parede(1, hw - EP * 0.5, -hd + EP, hd - EP, y0, y1, EP, 1, [])
		K.alvo = "inte"
		for i in range(1, nq):
			var xw := x_in0 + qw * i
			parede(1, xw, z_in0, z_in1, y0, y1 - LAJE, EPI, 0, [])
		# banheirinho no fundo de cada quarto
		for i in nq:
			var xa := x_in0 + qw * i + EPI * 0.5
			var xb := x_in0 + qw * (i + 1) - EPI * 0.5
			var zb := z_in0 + 2.0
			parede(0, zb, xa, xb, y0, y1 - LAJE, EPI, 0, [{"c": xa + (xb - xa) * 0.3, "w": PWI, "b": 0.0, "t": PH, "tipo": "porta_in"}])
			quartos.append([f, Rect2(xa, zb + EPI * 0.5, xb - xa, z_in1 - zb - EPI * 0.5), "hotel"])
			ocup.append([f, Rect2(xa + (xb - xa) * 0.3 - 0.8, zb - 1.0, 1.6, 2.0)])
			ocup.append([f, Rect2(x_in0 + qw * (i + 0.5) - qw * 0.22 - 0.8, z_in1 - 1.4, 1.6, 1.4)])
			_loot(Vector3(xa + (xb - xa) * 0.7, y0, z_in0 + 1.0))
		K.alvo = "pred"
		laje(Rect2(x_in0, z_in0, x_in1 - x_in0, z_in1 - z_in0), y1, LAJE, [], piso if f < n - 1 else laje_m, teto)
	_parapeito(n * AND, false, Rect2(), {})
	# corredor de fora (varanda em todos os andares) + escada de fora no fim (lado direito)
	var z0 := hd
	var z1 := hd + vr
	bx(["concreto", "concreto", "concreto", "concreto", "ceramica", "concreto"], Vector3(-hw, gy - 0.4, z0), Vector3(hw + 1.4, 0.0, z1), true, Color(0.92, 0.9, 0.86))
	bx(_w6("concreto"), Vector3(-hw + 0.3, gy - 0.3, z1), Vector3(hw - 0.3, -0.2, z1 + 0.45), true, Color(0.86, 0.84, 0.8))
	for f in range(1, n + 1):
		var yy := f * AND
		laje(Rect2(-hw, z0, w + 1.4, vr), yy, LAJE, [], "ceramica" if f < n else laje_m, "concreto")
		bx(_w6(ext), Vector3(-hw, yy - LAJE - 0.2, z1 - 0.1), Vector3(hw + 1.4, yy, z1), true, c_ext)
		if f < n:
			corrimao(Vector3(-hw + 0.1, yy, z1 - 0.1), Vector3(hw + 1.3, yy, z1 - 0.1))
			corrimao(Vector3(-hw + 0.1, yy, z0 + 0.1), Vector3(-hw + 0.1, yy, z1 - 0.1))
	var ncol := int(ceil(w / 4.0)) + 1
	for f in n:
		for i in ncol:
			var xc := lerpf(-hw + 0.2, hw + 1.2, float(i) / (ncol - 1))
			bx(_w6("concreto"), Vector3(xc - 0.14, f * AND, z1 - 0.38), Vector3(xc + 0.14, (f + 1) * AND - LAJE, z1 - 0.1), true, Color(0.94, 0.92, 0.88))
	# escada: encostada na parede direita, por fora, chegando no fim do corredor de cima
	var xa := hw + 0.15
	var xb := hw + 1.35
	for f in range(n - 1):
		var zt := z0 + 0.1
		escada(1, zt - ESC_L, zt, xa, xb, f * AND, (f + 1) * AND, "concreto", Color(0.88, 0.86, 0.82))
		corrimao(Vector3(xb, f * AND, zt - ESC_L + 0.3), Vector3(xb, (f + 1) * AND, zt), 1.0, false)
	_placa("placas", 5, n * AND, "laje", 0.0)
	_mobilia()

# ================================================================ barraco, trailer, ruína
func barraco() -> void:
	_base(Rect2(-hw, -hd, w, d))
	var y1 := 2.6
	var fr := [{"c": rng.randf_range(-hw + 1.0, hw - 1.0), "w": PW, "b": 0.0, "t": PH, "tipo": "porta"}]
	var lf := []
	if d > 4.5:
		lf.append({"c": 0.0, "w": 0.8, "b": 1.1, "t": 1.9, "tipo": "janela", "ven": false})
	parede(0, hd - EP * 0.5, -hw, hw, 0.0, y1, 0.1, 1, fr)
	parede(0, -hd + EP * 0.5, -hw, hw, 0.0, y1, 0.1, -1, [])
	parede(1, -hw + EP * 0.5, -hd + EP, hd - EP, 0.0, y1, 0.1, -1, lf)
	parede(1, hw - EP * 0.5, -hd + EP, hd - EP, 0.0, y1, 0.1, 1, [{"c": 0.0, "w": 0.8, "b": 1.1, "t": 1.9, "tipo": "janela", "ven": false}])
	telhado_meia(y1, "zinco", 0.35, 8.0)
	quartos.append([0, Rect2(-hw + EP, -hd + EP, w - 2 * EP, d - 2 * EP), "galpao" if rng.randf() < 0.5 else "casa"])
	_mobilia()

func trailer() -> void:
	# caixa de metal sobre rodas, piso a 0,4 m acima do piso do layout
	var y0 := 0.4
	var y1 := y0 + 2.4
	bx(_w6("metal_escuro"), Vector3(-hw + 0.3, gy - 0.1, -hd + 0.3), Vector3(hw - 0.3, y0, hd - 0.3), true, Color(0.4, 0.4, 0.4))
	for xr in [-hw * 0.45, hw * 0.45]:
		for zr in [-hd + 0.25, hd - 0.25]:
			K.tubo("borracha", P(Vector3(xr, gy + 0.38, zr - 0.15)), P(Vector3(xr, gy + 0.38, zr + 0.15)), 0.38, 10)
	bx(["aluminio", "aluminio", "aluminio", "aluminio", "piso_madeira", "metal"], Vector3(-hw, y0, -hd), Vector3(hw, y0 + 0.1, hd), true, Color(0.95, 0.95, 0.95))
	var px := rng.randf_range(-hw + 1.2, hw - 1.2)
	var fr := [{"c": px, "w": PW, "b": 0.0, "t": PH, "tipo": "porta", "sem_degrau": true}]
	for c in vagas(-hw + 0.4, hw - 0.4, [Vector2(px - 0.6, px + 0.6)], 1.0, 2.6, 0.5):
		fr.append({"c": c, "w": 1.0, "b": 1.0, "t": 1.8, "tipo": "janela", "ven": false})
	var cores: Array[Color] = [Color(0.95, 0.95, 0.92), Color(0.82, 0.9, 0.95), Color(0.95, 0.88, 0.76)]
	var cor: Color = cores[rng.randi() % 3]
	parede(0, hd - 0.06, -hw, hw, y0 + 0.1, y1, 0.12, 1, fr, "aluminio", "plastico", cor)
	parede(0, -hd + 0.06, -hw, hw, y0 + 0.1, y1, 0.12, -1, [{"c": 0.0, "w": 1.0, "b": 1.0, "t": 1.8, "tipo": "janela", "ven": false}], "aluminio", "plastico", cor)
	parede(1, -hw + 0.06, -hd + 0.12, hd - 0.12, y0 + 0.1, y1, 0.12, -1, [], "aluminio", "plastico", cor)
	parede(1, hw - 0.06, -hd + 0.12, hd - 0.12, y0 + 0.1, y1, 0.12, 1, [], "aluminio", "plastico", cor)
	bx(["aluminio", "aluminio", "aluminio", "aluminio", "aluminio", "plastico"], Vector3(-hw - 0.05, y1, -hd - 0.05), Vector3(hw + 0.05, y1 + 0.15, hd + 0.05), true, cor)
	# degraus da porta
	bx(_w6("metal_escuro"), Vector3(px - 0.5, gy, hd), Vector3(px + 0.5, y0 * 0.5, hd + 0.5), true)
	K.alvo = "inte"
	_movel("balcao", Vector3(-hw + 1.4, y0 + 0.1, -hd + 0.5), Vector2(2.4, 0.6), 0.9, 0)
	_movel("cama", Vector3(hw - 1.2, y0 + 0.1, 0.0), Vector2(2.0, 1.0), 0.5, 3)
	K.alvo = "pred"
	_loot(Vector3(0.0, y0 + 0.1, 0.0))

func ruina() -> void:
	_base(Rect2(-hw, -hd, w, d))
	var hb := rng.randf_range(2.0, 3.0)
	# paredes com o topo quebrado: pedaços de altura variável, alguns faltando
	var lados := [[0, hd - EP * 0.5, -hw, hw, 1], [0, -hd + EP * 0.5, -hw, hw, -1], [1, -hw + EP * 0.5, -hd + EP, hd - EP, -1], [1, hw - EP * 0.5, -hd + EP, hd - EP, 1]]
	var porta := rng.randf_range(-hw + 1.2, hw - 1.2)
	for li in lados.size():
		var L: Array = lados[li]
		var a: float = L[2]
		var e: float = L[3]
		var x := a
		while x < e - 0.05:
			var seg := minf(rng.randf_range(0.8, 1.8), e - x)
			var hh := hb * rng.randf_range(0.35, 1.0)
			var falta := rng.randf() < 0.12
			if li == 0 and x < porta + 0.8 and x + seg > porta - 0.8:
				# vão da porta (sem folha)
				var p0 := maxf(x, porta - 0.7)
				var p1 := minf(x + seg, porta + 0.7)
				if p0 > x + 0.05:
					_ruina_peca(int(L[0]), float(L[1]), x, p0, hh, int(L[4]))
				if x + seg > p1 + 0.05:
					_ruina_peca(int(L[0]), float(L[1]), p1, x + seg, hh, int(L[4]))
				if hh > 2.3:
					bx(_w6("madeira_escura"), _pp(int(L[0]), float(L[1]), p0, 2.1, -0.15), _pp(int(L[0]), float(L[1]), p1, 2.25, 0.15), false)
			elif not falta:
				# janela sem vidro de vez em quando
				if seg > 1.3 and hh > 1.8 and rng.randf() < 0.35:
					var m := x + seg * 0.5
					_ruina_peca(int(L[0]), float(L[1]), x, m - 0.45, hh, int(L[4]))
					_ruina_peca(int(L[0]), float(L[1]), m + 0.45, x + seg, hh, int(L[4]))
					_ruina_peca(int(L[0]), float(L[1]), m - 0.45, m + 0.45, 0.9, int(L[4]))
				else:
					_ruina_peca(int(L[0]), float(L[1]), x, x + seg, hh, int(L[4]))
			x += seg
	# entulho dentro
	for i in rng.randi_range(4, 9):
		var c := Vector3(rng.randf_range(-hw + 1, hw - 1), 0.0, rng.randf_range(-hd + 1, hd - 1))
		var s := Vector3(rng.randf_range(0.4, 1.0), rng.randf_range(0.2, 0.5), rng.randf_range(0.3, 0.8))
		bx_rot(_w6(ext), c + Vector3(0, s.y * 0.5, 0), s, rng.randf() * TAU, s.y > 0.35, c_ext * 0.9)
	# vigas caídas
	for i in rng.randi_range(1, 3):
		var a := Vector3(rng.randf_range(-hw + 1, hw - 1), 0.1, rng.randf_range(-hd + 1, hd - 1))
		var e := a + Vector3(rng.randf_range(-2.5, 2.5), rng.randf_range(0.3, 1.6), rng.randf_range(-2.5, 2.5))
		K.viga("madeira_escura", P(a), P(e), 0.18, 0.18)
	quartos.append([0, Rect2(-hw + EP, -hd + EP, w - 2 * EP, d - 2 * EP), "galpao"])
	_mobilia()

func _ruina_peca(ax: int, pc: float, a0: float, a1: float, h: float, fora: int) -> void:
	var mats := []
	var cols := []
	if ax == 0:
		mats = [ext, ext, ext if fora > 0 else inn, inn if fora > 0 else ext, ext, ext]
	else:
		mats = [ext if fora > 0 else inn, inn if fora > 0 else ext, ext, ext, ext, ext]
	for i in 6:
		cols.append(c_ext if mats[i] == ext else Color(0.9, 0.86, 0.8))
	_peca(ax, pc, a0, a1, 0.0, h, EP, mats, cols)

# ================================================================ galpões (galpão, armazém, oficina, usina, celeiro)
func galpao(tp: String) -> void:
	var H := float(b.get("alto", 5.0 if tp != "armazem" else 6.5))
	if tp == "oficina":
		H = 5.2
	var base_h := 1.0       # mureta de bloco embaixo
	var m_par := ext
	var cor := c_ext
	if tp == "celeiro":
		m_par = "madeira"
		cor = Color(0.72, 0.36, 0.3) if rng.randf() < 0.7 else Color(0.8, 0.74, 0.66)
		base_h = 0.0
	_base(Rect2(-hw, -hd, w, d))
	# vãos: portão grande na frente (sem folha), porta de gente do lado, janelas altas
	var pg := minf(w * 0.4, 5.0)
	if tp == "oficina":
		pg = 3.6
	var fr := []
	if tp == "oficina":
		fr.append({"c": -w * 0.22, "w": pg, "b": 0.0, "t": 4.0, "tipo": "vao"})
		fr.append({"c": w * 0.22, "w": pg, "b": 0.0, "t": 4.0, "tipo": "vao"})
	else:
		fr.append({"c": 0.0, "w": pg, "b": 0.0, "t": minf(4.5, H - 0.6), "tipo": "vao"})
	var lf := [{"c": rng.randf_range(-hd + 1.5, hd - 1.5), "w": PW, "b": 0.0, "t": PH, "tipo": "porta"}]
	var rt := []
	var proib_l := [Vector2(float(lf[0].c) - 0.6, float(lf[0].c) + 0.6)]
	if tp != "celeiro":
		for c in vagas(-hd + EP + 0.6, hd - EP - 0.6, proib_l, 1.6, 3.4, 0.5):
			lf.append({"c": c, "w": 1.6, "b": 2.6, "t": 3.4, "tipo": "janela"})
		for c in vagas(-hd + EP + 0.6, hd - EP - 0.6, [], 1.6, 3.4, 0.5):
			rt.append({"c": c, "w": 1.6, "b": 2.6, "t": 3.4, "tipo": "janela"})
	var bk := []
	if rng.randf() < 0.5:
		bk.append({"c": rng.randf_range(-hw + 1.5, hw - 1.5), "w": PW, "b": 0.0, "t": PH, "tipo": "porta"})
	var mi := "zinco" if m_par == "zinco" else "madeira"
	parede(0, hd - EP * 0.5, -hw, hw, 0.0, H, EP, 1, fr, m_par, mi, cor)
	parede(0, -hd + EP * 0.5, -hw, hw, 0.0, H, EP, -1, bk, m_par, mi, cor)
	parede(1, -hw + EP * 0.5, -hd + EP, hd - EP, 0.0, H, EP, -1, lf, m_par, mi, cor)
	parede(1, hw - EP * 0.5, -hd + EP, hd - EP, 0.0, H, EP, 1, rt, m_par, mi, cor)
	# pilares e tesouras (estrutura de aço aparente por dentro)
	K.alvo = "inte"
	var np := maxi(2, int(ceil(w / 6.0)) + 1)
	for i in np:
		var xx := lerpf(-hw + EP + 0.15, hw - EP - 0.15, float(i) / (np - 1))
		K.viga("metal_escuro", P(Vector3(xx, H - 0.3, -hd + EP)), P(Vector3(xx, H - 0.3, hd - EP)), 0.14, 0.3)
	K.alvo = "pred"
	var ang := 12.0 if tp != "celeiro" else 34.0
	var telha := "zinco" if tp != "celeiro" else "telha"
	telhado_duas_galpao(H, telha, 0.5, ang)
	# mezanino (armazém, usina, celeiro): plataforma nos fundos com escada
	if tp in ["armazem", "usina", "celeiro"] and d > 12.0 and w > 12.0:
		var zm0 := -hd + EP
		var zm1 := -hd + EP + minf(5.0, d * 0.35)
		var ym := 3.2
		laje(Rect2(-hw + EP, zm0, w - 2 * EP, zm1 - zm0), ym, 0.2, [], "piso_madeira" if tp == "celeiro" else "concreto", "metal_escuro")
		corrimao(Vector3(-hw + EP, ym, zm1), Vector3(hw - EP - 1.4, ym, zm1))
		var xa := hw - EP - 1.25
		escada(1, zm1 + ESC_L, zm1, xa, xa + 1.2, 0.0, ym, "metal", Color(0.5, 0.52, 0.5))
		ocup.append([0, Rect2(xa - 0.3, zm1, 1.6, ESC_L + 1.0)])
		ocup.append([0, Rect2(-hw, zm0, w, zm1 - zm0 + 0.2)])
		for i in 3:
			_loot(Vector3(lerpf(-hw + 2, hw - 3, i / 2.0), ym, (zm0 + zm1) * 0.5))
		if tp == "usina" and H > 9.0:
			var ym2 := 6.4
			laje(Rect2(-hw + EP, zm0, 4.0, zm1 - zm0), ym2, 0.2, [], "concreto", "metal_escuro")
			escada(0, -hw + EP + 4.0 + ESC_L, -hw + EP + 4.0, zm1 - 1.2, zm1, ym, ym2, "metal", Color(0.5, 0.52, 0.5))
			corrimao(Vector3(-hw + EP, ym2, zm1), Vector3(-hw + EP + 4.0, ym2, zm1))
			_loot(Vector3(-hw + 2.0, ym2, (zm0 + zm1) * 0.5))
	if tp == "oficina":
		# bancadas e pneus
		K.alvo = "inte"
		_movel("balcao", Vector3(0.0, 0.0, -hd + EP + 0.4), Vector2(4.0, 0.7), 0.95, 0)
		K.alvo = "pred"
	ocup.append([0, Rect2(-pg * 0.5 - 0.5, hd - 3.0, pg + 1.0, 3.0)])
	quartos.append([0, Rect2(-hw + EP, -hd + EP, w - 2 * EP, d - 2 * EP), "galpao"])
	if tp == "celeiro":
		for i in 6:
			var c := Vector3(rng.randf_range(-hw + 1.5, hw - 1.5), 0.0, rng.randf_range(0.0, hd - 2.0))
			bx(_w6("tecido"), c + Vector3(-0.6, 0, -0.4), c + Vector3(0.6, 0.8, 0.4), true, Color(0.86, 0.74, 0.42))
	_mobilia()

## telhado de duas águas de galpão (parede do oitão sobe junto; sem forro: dá para ver a estrutura)
func telhado_duas_galpao(H: float, m: String, ov: float, ang: float) -> void:
	var t := tan(deg_to_rad(ang))
	var yr := H + hd * t
	var ye := H - ov * t
	var x0 := -hw - ov
	var x1 := hw + ov
	_plano_telhado(Vector3(x0, ye, hd + ov), Vector3(x1, ye, hd + ov), Vector3(x1, yr, 0.0), Vector3(x0, yr, 0.0), m, 0.08)
	_plano_telhado(Vector3(x1, ye, -hd - ov), Vector3(x0, ye, -hd - ov), Vector3(x0, yr, 0.0), Vector3(x1, yr, 0.0), m, 0.08)
	bx(_w6(m), Vector3(x0, yr - 0.05, -0.15), Vector3(x1, yr + 0.06, 0.15), false, Color(0.85, 0.85, 0.85))
	for s in [-1.0, 1.0]:
		var xo: float = s * hw
		var xi: float = s * (hw - EP)
		var nw := (T.basis * Vector3(s, 0, 0)).normalized()
		var m_o := ext if String(b.tipo) != "celeiro" else "madeira"
		var cor := c_ext if String(b.tipo) != "celeiro" else Color(0.72, 0.36, 0.3)
		K.tri_w(m_o, P(Vector3(xo, H, -hd)), P(Vector3(xo, H, hd)), P(Vector3(xo, yr, 0.0)), nw, cor)
		K.tri_w(m_o, P(Vector3(xi, H, -hd + EP)), P(Vector3(xi, H, hd - EP)), P(Vector3(xi, yr - EP * t, 0.0)), -nw, cor * 0.9)
		K.col_tri(P(Vector3(xo, H, -hd)), P(Vector3(xo, H, hd)), P(Vector3(xo, yr, 0.0)))

# ================================================================ hangar (telhado em arco, frente aberta)
func hangar() -> void:
	var H := float(b.get("alto", 10.0))
	var hp := 4.0               # altura da parede lateral
	_base(Rect2(-hw, -hd, w, d))
	var seg := 14
	# arco: de x = -hw (y = hp) a x = hw (y = hp), topo em H; elipse
	var pts := []
	for i in seg + 1:
		var a := PI * float(i) / seg
		pts.append(Vector2(-cos(a) * hw, hp + sin(a) * (H - hp)))
	for i in seg:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		var A := Vector3(p0.x, p0.y, hd + 0.3)
		var B := Vector3(p1.x, p1.y, hd + 0.3)
		var C := Vector3(p1.x, p1.y, -hd - 0.3)
		var D := Vector3(p0.x, p0.y, -hd - 0.3)
		var nl := (B - A).cross(D - A).normalized()
		if nl.y < 0.0 and absf(nl.x) < 0.99:
			nl = -nl
		var mid := (p0 + p1) * 0.5
		if Vector2(nl.x, nl.y).dot(Vector2(mid.x, mid.y - hp)) < 0.0:
			nl = -nl
		K.face_n("zinco", P(A), P(B), P(C), P(D), (T.basis * nl).normalized(), Color(0.92, 0.92, 0.9))
		K.face_n("zinco", P(A - nl * 0.1), P(B - nl * 0.1), P(C - nl * 0.1), P(D - nl * 0.1), (T.basis * -nl).normalized(), Color(0.7, 0.7, 0.7))
		K.col_quad(P(A), P(B), P(C), P(D))
		# arcos de aço por dentro
	K.alvo = "inte"
	for zz in [-hd + 2.0, -hd * 0.33, hd * 0.33, hd - 2.0]:
		for i in seg:
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[i + 1]
			K.viga("metal_escuro", P(Vector3(p0.x * 0.98, p0.y - 0.15, zz)), P(Vector3(p1.x * 0.98, p1.y - 0.15, zz)), 0.2, 0.25)
	K.alvo = "pred"
	# paredes laterais baixas e fundo
	var lf := [{"c": -hd * 0.5, "w": PW, "b": 0.0, "t": PH, "tipo": "porta"}]
	parede(1, -hw + EP * 0.5, -hd, hd, 0.0, hp, EP, -1, lf, "zinco", "zinco", c_ext)
	parede(1, hw - EP * 0.5, -hd, hd, 0.0, hp, EP, 1, [], "zinco", "zinco", c_ext)
	# fundo: parede cheia até o arco (triângulos em leque)
	for zf in [-hd]:
		parede(0, zf + EP * 0.5, -hw + EP, hw - EP, 0.0, hp, EP, -1, [{"c": hw * 0.4, "w": PW, "b": 0.0, "t": PH, "tipo": "porta"}], "zinco", "zinco", c_ext)
		for i in seg:
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[i + 1]
			var nw := (T.basis * Vector3(0, 0, -1)).normalized()
			K.quad("zinco", P(Vector3(p0.x, hp, zf)), P(Vector3(p1.x, hp, zf)), P(Vector3(p1.x, p1.y, zf)), P(Vector3(p0.x, p0.y, zf)), nw,
				Vector2(p0.x / 2.0, 0), Vector2(p1.x / 2.0, 0), Vector2(p1.x / 2.0, -(p1.y - hp) / 2.0), Vector2(p0.x / 2.0, -(p0.y - hp) / 2.0), c_ext)
			K.quad("zinco", P(Vector3(p0.x, hp, zf + 0.1)), P(Vector3(p1.x, hp, zf + 0.1)), P(Vector3(p1.x, p1.y, zf + 0.1)), P(Vector3(p0.x, p0.y, zf + 0.1)), -nw,
				Vector2(p0.x / 2.0, 0), Vector2(p1.x / 2.0, 0), Vector2(p1.x / 2.0, -(p1.y - hp) / 2.0), Vector2(p0.x / 2.0, -(p0.y - hp) / 2.0), Color(0.75, 0.75, 0.75))
			K.col_quad(P(Vector3(p0.x, hp, zf)), P(Vector3(p1.x, hp, zf)), P(Vector3(p1.x, p1.y, zf)), P(Vector3(p0.x, p0.y, zf)))
	# frente: só a testeira em cima do vão (portão aberto)
	var yv := 6.5
	for i in seg:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		var y0a := maxf(yv, hp)
		if p0.y <= y0a and p1.y <= y0a:
			continue
		var nw := (T.basis * Vector3(0, 0, 1)).normalized()
		var a0 := maxf(p0.y, y0a)
		var a1 := maxf(p1.y, y0a)
		K.quad("zinco", P(Vector3(p0.x, y0a, hd)), P(Vector3(p1.x, y0a, hd)), P(Vector3(p1.x, a1, hd)), P(Vector3(p0.x, a0, hd)), nw,
			Vector2(p0.x / 2.0, 0), Vector2(p1.x / 2.0, 0), Vector2(p1.x / 2.0, -(a1 - y0a) / 2.0), Vector2(p0.x / 2.0, -(a0 - y0a) / 2.0), c_ext * Color(0.9, 0.95, 1.0))
		K.col_quad(P(Vector3(p0.x, y0a, hd)), P(Vector3(p1.x, y0a, hd)), P(Vector3(p1.x, a1, hd)), P(Vector3(p0.x, a0, hd)))
	# pilares da frente
	for s in [-1.0, 1.0]:
		bx(_w6("metal_escuro"), Vector3(s * hw - 0.3, 0.0, hd - 0.3), Vector3(s * hw + 0.3, maxf(hp, yv), hd + 0.3), true)
	bx(_w6("metal_escuro"), Vector3(-hw, yv - 0.4, hd - 0.2), Vector3(hw, yv, hd + 0.2), true)
	quartos.append([0, Rect2(-hw + 1.0, -hd + 1.0, w - 2.0, d - 2.0), "galpao"])
	_mobilia()

# ================================================================ posto (cobertura das bombas)
func cobertura_posto() -> void:
	var H := 5.4
	# piso de concreto
	bx(["concreto", "concreto", "concreto", "concreto", "concreto", "concreto"], Vector3(-hw - 3, gy - 0.3, -hd - 3), Vector3(hw + 3, 0.0, hd + 3), true, Color(0.82, 0.8, 0.76))
	# colunas
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Vector3(sx * (hw - 2.5), 0, sz * (hd - 2.5))
			bx(_w6("pintura"), c + Vector3(-0.3, 0, -0.3), c + Vector3(0.3, H, 0.3), true, Color(0.95, 0.95, 0.95))
	# laje e testeira com o nome
	bx(_w6("pintura"), Vector3(-hw, H, -hd), Vector3(hw, H + 0.35, hd), true, Color(0.96, 0.96, 0.96))
	var uv := Rect2(0, 0.004, 1, 1.0 / 8.0 - 0.008)
	for s in [1.0, -1.0]:
		bx(["pintura", "pintura", "placas" if s > 0 else "pintura", "placas" if s < 0 else "pintura", "pintura", "pintura"],
			Vector3(-hw - 0.05, H + 0.35, s * hd - 0.05), Vector3(hw + 0.05, H + 1.35, s * hd + 0.05), true, Color.WHITE, {"uvr": uv})
	for s in [1.0, -1.0]:
		bx(_w6("pintura"), Vector3(s * hw - 0.05, H + 0.35, -hd), Vector3(s * hw + 0.05, H + 1.35, hd), true, Color(0.78, 0.16, 0.14))
	# ilhas com bombas
	for xx in [-hw * 0.45, hw * 0.45]:
		bx(_w6("concreto"), Vector3(xx - 0.7, 0.0, -hd + 3.0), Vector3(xx + 0.7, 0.22, hd - 3.0), true, Color(0.9, 0.86, 0.3))
		for zz in [-hd * 0.3, hd * 0.3]:
			var c := Vector3(xx, 0.22, zz)
			bx(_w6("pintura"), c + Vector3(-0.35, 0, -0.5), c + Vector3(0.35, 1.7, 0.5), true, Color(0.85, 0.2, 0.16))
			bx(_w6("metal_escuro"), c + Vector3(-0.37, 1.0, -0.3), c + Vector3(0.37, 1.45, 0.3), false)
			_loot(Vector3(xx + 1.3, 0.0, zz))

# ================================================================ plataforma da estação
func plataforma() -> void:
	var hp := 0.9
	bx(["concreto", "concreto", "concreto", "concreto", "concreto", "concreto"], Vector3(-hw, gy - 0.2, -hd), Vector3(hw, hp, hd), true, Color(0.84, 0.82, 0.78))
	# faixa amarela na beirada do lado do trilho (frente local +z = norte, k=2)
	bx(_w6("faixa"), Vector3(-hw, hp, hd - 0.4), Vector3(hw, hp + 0.01, hd - 0.05), false, Color.WHITE)
	# rampas nas pontas
	for s in [-1.0, 1.0]:
		var xa: float = s * hw
		var xb: float = s * (hw + 4.5)
		var y0 := gy
		var A := Vector3(xa, hp, -hd)
		var B := Vector3(xa, hp, hd)
		var C := Vector3(xb, y0, hd)
		var D := Vector3(xb, y0, -hd)
		var nl := Vector3(s * (hp - y0), 4.5, 0).normalized()
		K.face_n("concreto", P(A), P(B), P(C), P(D), (T.basis * nl).normalized(), Color(0.84, 0.82, 0.78))
		var q0 := P(Vector3(minf(xa, xb), 0, -hd))
		var q1 := P(Vector3(maxf(xa, xb), 0, hd))
		var aw := axw(0)
		var pa := P(Vector3(xb, y0, 0))
		var pb2 := P(Vector3(xa, hp, 0))
		K.rampa(minf(q0.x, q1.x), maxf(q0.x, q1.x), minf(q0.z, q1.z), maxf(q0.z, q1.z), aw, pa.x if aw == 0 else pa.z, pb2.x if aw == 0 else pb2.z, pa.y, pb2.y)
	# cobertura no meio
	var cw := minf(40.0, w * 0.5)
	var nc := int(cw / 6.0) + 1
	for i in nc:
		var xx := lerpf(-cw * 0.5, cw * 0.5, float(i) / (nc - 1))
		bx(_w6("metal_escuro"), Vector3(xx - 0.12, hp, -0.12), Vector3(xx + 0.12, hp + 3.4, 0.12), true)
	_plano_telhado(Vector3(-cw * 0.5 - 0.5, hp + 3.4, -hd - 0.4), Vector3(cw * 0.5 + 0.5, hp + 3.4, -hd - 0.4), Vector3(cw * 0.5 + 0.5, hp + 3.7, hd + 0.4), Vector3(-cw * 0.5 - 0.5, hp + 3.7, hd + 0.4), "zinco", 0.08)
	# bancos e placa
	for i in 4:
		var xx := lerpf(-cw * 0.4, cw * 0.4, i / 3.0)
		bx(_w6("madeira"), Vector3(xx - 0.9, hp + 0.42, -hd + 0.5), Vector3(xx + 0.9, hp + 0.48, -hd + 0.95), false)
		bx(_w6("metal_escuro"), Vector3(xx - 0.85, hp, -hd + 0.6), Vector3(xx - 0.8, hp + 0.42, -hd + 0.85), false)
		bx(_w6("metal_escuro"), Vector3(xx + 0.8, hp, -hd + 0.6), Vector3(xx + 0.85, hp + 0.42, -hd + 0.85), false)
		_loot(Vector3(xx + 2.0, hp, 0.0))
	var uv := Rect2(0, 7.0 / 8.0 + 0.004, 1, 1.0 / 8.0 - 0.008)
	bx(["metal_escuro", "metal_escuro", "placas", "placas", "metal_escuro", "metal_escuro"], Vector3(-3.0, hp + 2.5, -0.06), Vector3(3.0, hp + 3.2, 0.06), false, Color.WHITE, {"uvr": uv})

# ================================================================ torre de vigia (escada a 44°, cabine aberta)
func torre_vigia() -> void:
	var hp := 6.0
	var s := hw
	bx(_w6("concreto"), Vector3(-s, gy - 0.3, -s), Vector3(s, 0.0, s), true, Color(0.8, 0.78, 0.74))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Vector3(sx * (s - 0.2), 0, sz * (s - 0.2))
			bx(_w6("concreto"), c + Vector3(-0.2, 0, -0.2), c + Vector3(0.2, hp - 0.25, 0.2), true, Color(0.86, 0.84, 0.8))
	# dois lances de 3 m (44°) por dentro, faixas lado a lado
	var la := Rect2(-s + 0.45, -s + 0.45, 3.1, 1.0)
	var lb := Rect2(-s + 0.45, -s + 1.45, 3.1, 1.0)
	escada(0, la.position.x, la.end.x, la.position.y, la.end.y, 0.0, 3.0, "metal", Color(0.45, 0.47, 0.45))
	# patamar
	bx(_w6("metal"), Vector3(la.end.x, 2.85, la.position.y), Vector3(s - 0.2, 3.0, lb.end.y), true, Color(0.45, 0.47, 0.45))
	escada(0, lb.end.x, lb.position.x, lb.position.y, lb.end.y, 3.0, hp, "metal", Color(0.45, 0.47, 0.45))
	# piso da cabine com o buraco da escada
	laje(Rect2(-s, -s, 2 * s, 2 * s), hp, 0.25, [lb], "concreto", "concreto")
	corrimao(Vector3(lb.position.x + 1.0, hp, lb.end.y), Vector3(lb.end.x, hp, lb.end.y))
	corrimao(Vector3(lb.end.x, hp, lb.position.y), Vector3(lb.end.x, hp, lb.end.y))
	# meia parede + colunas + teto
	var y0 := hp
	parede(0, s - 0.1, -s, s, y0, y0 + 1.1, 0.2, 1, [], "concreto", "concreto", Color(0.86, 0.84, 0.8))
	parede(0, -s + 0.1, -s, s, y0, y0 + 1.1, 0.2, -1, [], "concreto", "concreto", Color(0.86, 0.84, 0.8))
	parede(1, -s + 0.1, -s + 0.2, s - 0.2, y0, y0 + 1.1, 0.2, -1, [], "concreto", "concreto", Color(0.86, 0.84, 0.8))
	parede(1, s - 0.1, -s + 0.2, s - 0.2, y0, y0 + 1.1, 0.2, 1, [], "concreto", "concreto", Color(0.86, 0.84, 0.8))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Vector3(sx * (s - 0.15), y0, sz * (s - 0.15))
			bx(_w6("concreto"), c + Vector3(-0.12, 0, -0.12), c + Vector3(0.12, 2.3, 0.12), true, Color(0.86, 0.84, 0.8))
	bx(["concreto", "concreto", "concreto", "concreto", "zinco", "concreto"], Vector3(-s - 0.3, y0 + 2.3, -s - 0.3), Vector3(s + 0.3, y0 + 2.5, s + 0.3), true, Color(0.8, 0.78, 0.74))
	_loot(Vector3(1.0, y0, 1.2))
	_loot(Vector3(-1.2, 0.0, 1.5))
	# sacos de areia em volta da base
	for i in 6:
		var a := TAU * i / 6.0
		var c := Vector3(cos(a) * (s + 1.0), 0.0, sin(a) * (s + 1.0))
		bx_rot(_w6("sacos"), c + Vector3(0, 0.35, 0), Vector3(1.4, 0.7, 0.5), -a + PI * 0.5, true)

# ================================================================ bunker
func bunker() -> void:
	var H := 2.7
	var e := 0.5
	_base(Rect2(-hw, -hd, w, d))
	var fr := [{"c": 0.0, "w": PW, "b": 0.0, "t": PH, "tipo": "porta"}]
	for c in [-hw * 0.6, hw * 0.6]:
		fr.append({"c": c, "w": 1.2, "b": 1.25, "t": 1.55, "tipo": "vao"})
	var sl := [{"c": 0.0, "w": 1.6, "b": 1.25, "t": 1.55, "tipo": "vao"}]
	parede(0, hd - e * 0.5, -hw, hw, 0.0, H, e, 1, fr, "concreto", "concreto", Color(0.78, 0.77, 0.72))
	parede(0, -hd + e * 0.5, -hw, hw, 0.0, H, e, -1, sl, "concreto", "concreto", Color(0.78, 0.77, 0.72))
	parede(1, -hw + e * 0.5, -hd + e, hd - e, 0.0, H, e, -1, sl, "concreto", "concreto", Color(0.78, 0.77, 0.72))
	parede(1, hw - e * 0.5, -hd + e, hd - e, 0.0, H, e, 1, sl, "concreto", "concreto", Color(0.78, 0.77, 0.72))
	bx(["concreto", "concreto", "concreto", "concreto", "terra_piso", "concreto"], Vector3(-hw - 0.3, H, -hd - 0.3), Vector3(hw + 0.3, H + 0.45, hd + 0.3), true, Color(0.78, 0.77, 0.72))
	# sacos em cima
	for i in 4:
		var x := lerpf(-hw + 1.0, hw - 1.0, i / 3.0)
		bx(_w6("sacos"), Vector3(x - 0.7, H + 0.45, hd - 0.2), Vector3(x + 0.7, H + 0.95, hd + 0.3), true)
	quartos.append([0, Rect2(-hw + e, -hd + e, w - 2 * e, d - 2 * e), "galpao"])
	_mobilia()

# ================================================================ observatório (octógono com cúpula)
func observatorio() -> void:
	var R := hw                 # raio da face (apótema)
	var H := 5.0
	var lado := 2.0 * R * tan(PI / 8.0)
	_base(Rect2(-hw, -hd, w, d))
	# 8 paredes: as 4 retas (eixos) com vãos; as 4 diagonais lisas (giradas)
	for i in 8:
		var a := i * PI / 4.0
		var nrm := Vector3(sin(a), 0, cos(a))
		var c := nrm * (R - EP * 0.5)
		if i % 2 == 0:
			var vs := []
			if i == 0:
				vs.append({"c": 0.0, "w": PW, "b": 0.0, "t": PH, "tipo": "porta"})
			else:
				vs.append({"c": 0.0, "w": 1.0, "b": 1.0, "t": 2.2, "tipo": "janela", "ven": false})
			match i:
				0:
					parede(0, R - EP * 0.5, -lado * 0.5 - 0.05, lado * 0.5 + 0.05, 0.0, H, EP, 1, vs, "concreto", "reboco_int", Color(0.95, 0.94, 0.9))
				2:
					parede(1, R - EP * 0.5, -lado * 0.5 - 0.05, lado * 0.5 + 0.05, 0.0, H, EP, 1, vs, "concreto", "reboco_int", Color(0.95, 0.94, 0.9))
				4:
					parede(0, -R + EP * 0.5, -lado * 0.5 - 0.05, lado * 0.5 + 0.05, 0.0, H, EP, -1, vs, "concreto", "reboco_int", Color(0.95, 0.94, 0.9))
				6:
					parede(1, -R + EP * 0.5, -lado * 0.5 - 0.05, lado * 0.5 + 0.05, 0.0, H, EP, -1, vs, "concreto", "reboco_int", Color(0.95, 0.94, 0.9))
		else:
			var xf := T * Transform3D(Basis(Vector3.UP, a), c + Vector3(0, H * 0.5, 0))
			K.caixa(["concreto", "concreto", "concreto", "reboco_int", "concreto", "concreto"], xf, Vector3(lado + 0.1, H, EP), Color(0.95, 0.94, 0.9))
			K.col(xf, Vector3(lado + 0.1, H, EP))
	# anel de cima e cúpula
	K.alvo = "pred"
	var top := P(Vector3(0, H, 0))
	K.cilindro("concreto", top, R + 0.15, 0.35, 16, Color(0.92, 0.91, 0.88), true)
	K.cupula("aluminio", top + Vector3(0, 0.35, 0), R - 0.2, 20, 7, Color(0.95, 0.96, 0.97))
	# fenda da cúpula (faixa escura)
	for j in 6:
		var b0 := PI * 0.5 * j / 6.0
		var b1 := PI * 0.5 * (j + 1) / 6.0
		var rr := R - 0.15
		var p0 := Vector3(-0.6, sin(b0) * rr, cos(b0) * rr)
		var p1 := Vector3(0.6, sin(b0) * rr, cos(b0) * rr)
		var p2 := Vector3(0.6, sin(b1) * rr, cos(b1) * rr)
		var p3 := Vector3(-0.6, sin(b1) * rr, cos(b1) * rr)
		var off := Vector3(0, H + 0.35, 0)
		var nl := Vector3(0, sin((b0 + b1) * 0.5), cos((b0 + b1) * 0.5))
		K.face_n("metal_escuro", P(p0 + off), P(p1 + off), P(p2 + off), P(p3 + off), (T.basis * nl).normalized())
	# colisão da cúpula (triângulos grossos)
	var seg := 12
	for j in 4:
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var b0 := PI * 0.5 * j / 4.0
			var b1 := PI * 0.5 * (j + 1) / 4.0
			var rr := R - 0.2
			var q := []
			for ab in [[a0, b0], [a1, b0], [a1, b1], [a0, b1]]:
				q.append(Vector3(cos(ab[0]) * cos(ab[1]) * rr, H + 0.35 + sin(ab[1]) * rr, sin(ab[0]) * cos(ab[1]) * rr))
			K.col_quad(P(q[0]), P(q[1]), P(q[2]), P(q[3]))
	# laje do teto por baixo da cúpula (forro) e telescópio no meio
	laje(Rect2(-R + EP, -R + EP, 2 * (R - EP), 2 * (R - EP)), H, 0.2, [], "concreto", "reboco_int")
	K.alvo = "inte"
	K.cilindro("concreto", P(Vector3(0, 0, 0)), 0.6, 1.2, 12, Color(0.8, 0.8, 0.78))
	K.tubo("pintura", P(Vector3(0, 1.6, -1.2)), P(Vector3(0, 3.4, 1.6)), 0.35, 14, Color(0.92, 0.92, 0.94))
	K.tubo("metal_escuro", P(Vector3(0, 1.2, 0)), P(Vector3(0, 2.4, 0.2)), 0.15, 8)
	K.alvo = "pred"
	_col(Vector3(-0.6, 0, -0.6), Vector3(0.6, 1.2, 0.6))
	quartos.append([0, Rect2(-R + 1.2, -R + 1.2, 2 * R - 2.4, R - 2.0), "escritorio"])
	quartos.append([0, Rect2(-R + 1.2, 0.9, 2 * R - 2.4, R - 2.0), "escritorio"])
	ocup.append([0, Rect2(-1.2, -1.2, 2.4, 2.4)])
	ocup.append([0, Rect2(-1.0, R - 2.2, 2.0, 2.2)])
	_mobilia()
