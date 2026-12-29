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
var jan_ocup: Array = [] # [andar, Rect2] frente das janelas por dentro (móvel não tampa: dá para pular)
var conta := {"predios": 0, "loot": 0, "portas": 0, "vidros": 0, "escadas": 0}
# acabamento das casas (casa() liga "fino"; os outros prédios continuam como eram)
var fino := false
var rdeco := RandomNumberGenerator.new()   # sorteios só de enfeite (não mexem nas portas, janelas, móveis e loot)
var vari := {}                  # escolhas de enfeite do prédio atual (_paleta)
var c_int := Color.WHITE        # tinta das paredes de dentro
var c_barra := Color(-1, 0, 0)  # barra pintada embaixo nas paredes de dentro (r < 0 = sem barra)
var c_base := Color.WHITE       # soco (faixa de baixo das paredes de fora)
var c_suj := Color(0.7, 0.6, 0.48)   # sujeira (multiplica a cor da parede)
var y_suj := 0.0                # chão em volta, no mundo (sujeira subindo da terra)
var paredes_reg: Array = []     # paredes feitas pelo parede() com fino (acabamento de fora e de dentro)
var teto_ocup: Array = []       # retângulos ocupados em cima da laje (escada, loot, caixa d'água...)
var _pf := 0.0                  # porta da frente (x local)
var _par_me := ""               # parede sendo feita: material e cor de fora (manchas das janelas)
var _par_cf := Color.WHITE
var _plan := {}                 # planta da casa atual (escadas) para o acabamento de dentro
var _uso_m := ""                # uso do cômodo sendo mobiliado (detalhes dos móveis)
var m_verga := "concreto"       # peitoris e vergas
var c_verga := Color.WHITE
var c_guarn := Color.WHITE      # guarnição (faixa em volta das janelas e portas)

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
	fino = false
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
	jan_ocup.clear()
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
			jan = {"w": 1.2, "h": 1.35, "p": 0.95, "ven": true, "vid": 0}
		"reboco":
			ext = "reboco"
			inn = "reboco_int"
			piso = "ladrilho" if rng.randf() < 0.45 else "ceramica"
			teto = "reboco_int"
			mold = "pintura"
			c_ext = PASTEL[rng.randi() % PASTEL.size()]
			jan = {"w": 1.2, "h": 1.4, "p": 0.9, "ven": true, "vid": 0}
		"tijolo":
			ext = "tijolo"
			inn = "reboco_int"
			piso = "piso_madeira"
			teto = "reboco_int"
			mold = "concreto"
			c_ext = Color(1, 1, 1) if rng.randf() < 0.6 else Color(0.92, 0.86, 0.82)
			jan = {"w": 1.2, "h": 1.5, "p": 0.85, "ven": false, "vid": 0}
		"madeira":
			ext = "madeira"
			inn = "madeira" if rng.randf() < 0.5 else "reboco_int"
			piso = "piso_madeira"
			teto = "madeira"
			mold = "madeira_escura"
			c_ext = MADEIRA_T[rng.randi() % MADEIRA_T.size()]
			jan = {"w": 1.2, "h": 1.35, "p": 0.9, "ven": rng.randf() < 0.5, "vid": 0}
		"metal":
			ext = "zinco"
			inn = "zinco"
			piso = "concreto"
			teto = "zinco"
			mold = "metal_escuro"
			c_ext = Color(1, 1, 1) if rng.randf() < 0.5 else Color(0.9, 0.93, 0.95)
			jan = {"w": 1.4, "h": 1.25, "p": 1.0, "ven": false, "vid": 1}
		"concreto":
			ext = "concreto" if rng.randf() < 0.6 else "bloco"
			inn = "reboco_int"
			piso = "ladrilho" if rng.randf() < 0.3 else "concreto"
			teto = "reboco_int"
			mold = "metal"
			c_ext = CONCRETO_T[rng.randi() % CONCRETO_T.size()]
			jan = {"w": 1.4, "h": 1.35, "p": 0.95, "ven": false, "vid": 0}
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
func parede(ax: int, pc: float, a0: float, a1: float, y0: float, y1: float, esp: float, fora: int, vaos: Array, me := "", mi := "", cf := Color(-1, 0, 0), ci := Color(-1, 0, 0)) -> void:
	if me == "":
		me = ext
	if mi == "":
		mi = inn
	if cf.r < 0.0:
		cf = c_ext
	var W := Color.WHITE
	if ci.r >= 0.0:
		W = ci
	elif fino:
		W = c_int
	if fino:
		# guarda a parede para o acabamento (sujeira por fora, rodapé e barra por dentro)
		paredes_reg.append({"ax": ax, "pc": pc, "a0": a0, "a1": a1, "y0": y0, "y1": y1, "esp": esp, "fora": fora,
			"vaos": vaos.duplicate(), "me": me, "cf": cf, "para": ci.r >= 0.0})
		_par_me = me
		_par_cf = cf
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
	# passagem livre dos dois lados de portas e vãos de chão (nenhum móvel ou carga fica na frente)
	var fl := floori((yb + 0.6) / AND)
	var chao := float(v.get("b", 0.0)) < 0.3 and yt - yb > 1.8
	if tipo == "porta" or tipo == "porta_in" or (tipo == "vao" and chao):
		if ax == 0:
			ocup.append([fl, Rect2(o0 - 0.35, pc - 1.4, (o1 - o0) + 0.7, 2.8)])
		else:
			ocup.append([fl, Rect2(pc - 1.4, o0 - 0.35, 2.8, (o1 - o0) + 0.7)])
	elif (tipo == "janela" or tipo == "vitrine") and yt - yb > 0.9:
		var jf := esp * 0.5 + 0.9
		if ax == 0:
			jan_ocup.append([fl, Rect2(o0 - 0.15, pc - jf, (o1 - o0) + 0.3, jf * 2.0)])
		else:
			jan_ocup.append([fl, Rect2(pc - jf, o0 - 0.15, jf * 2.0, (o1 - o0) + 0.3)])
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
			var p0 := _pp(ax, pc, o0 - 0.25, gy - 1.6, s * esp * 0.5)
			var p1 := _pp(ax, pc, o1 + 0.25, -0.2, s * (esp * 0.5 + 0.55))
			bx(_w6("concreto"), p0, p1, true, Color(0.9, 0.88, 0.84))
		if fino and tipo == "porta" and fora != 0:
			_guarnicao_porta(ax, pc, o0, o1, yb, yt, esp, fora)
	elif tipo == "janela" or tipo == "vitrine":
		var a := _pp(ax, pc, o0, yb)
		var bq := _pp(ax, pc, o1, yb)
		var c := _pp(ax, pc, o1, yt)
		var dq := _pp(ax, pc, o0, yt)
		K.vidro(P(a), P(bq), P(c), P(dq), 1 if tipo == "vitrine" else int(jan.vid))
		conta.vidros += 1
		if fino and fora != 0:
			_guarnicao_janela(ax, pc, o0, o1, yb, yt, esp, fora, tipo, v)
		elif fora != 0:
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
	fino = true
	paredes_reg.clear()
	teto_ocup.clear()
	_paleta(cfg, tel)
	var rc := EP if bool(vari.canto) else 0.0     # cantos redondos (adobe): frente e fundos param antes do canto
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
	var ef_za := hd - EP - 0.9 + 0.65
	_plan = {"lanes": lanes, "xs": xs, "xe": xe, "lA": lA, "lB": lB, "terraco": terraco, "tem_xp": tem_xp, "xp": xp,
		"ef_za": ef_za, "ef_z0": ef_za - ESC_L * (n * AND / AND)}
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
			# porta dos fundos (fora da escada); "fundos" no layout: 1 = obrigatória, 0 = proibida (sem a chave, sorteio)
			var tem_bk := uso != "banco" and rng.randf() < 0.75
			if b.has("fundos") and uso != "banco":
				tem_bk = int(b.fundos) == 1
			if tem_bk:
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
		parede(0, hd - EP * 0.5, -hw + rc, hw - rc, y0, y1, EP, 1, fr_v)
		parede(0, -hd + EP * 0.5, -hw + rc, hw - rc, y0, y1, EP, -1, bk_v)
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
			_platibanda(topo, terraco and lanes > 0, lA if (n % 2) == 1 else lB)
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
	var caixa := false
	if tel == "laje" and not terraco and rng.randf() < 0.35:
		# mesmos sorteios do rng de antes (móveis e loot continuam iguais); a caixa d'água vai junto das coisas do telhado
		rng.randf_range(-hw + 1.5, hw - 1.5)
		rng.randf_range(-hd + 1.5, hd - 1.5)
		caixa = true
	if tel == "laje":
		if cfg.get("torre", false):
			teto_ocup.append(Rect2(-2.0, -2.0, 4.0, 4.0))
		if b.has("escada_fora"):
			teto_ocup.append(Rect2(hw - EP - 2.2, hd - EP - 2.3, 2.2, 2.8))
		_coisas_telhado(topo, caixa)
	_acabamento_ext(topo)
	_mobilia()
	_acabamento_int()
	fino = false

## alicerce + piso térreo (o topo é o piso)
func _base(r: Rect2) -> void:
	var bm := "pedra" if ext == "adobe" else "concreto"
	bx([bm, bm, bm, bm, piso, bm], Vector3(r.position.x, gy - 1.6, r.position.y), Vector3(r.end.x, 0.0, r.end.y), true, Color(0.85, 0.82, 0.78) if bm == "concreto" else Color.WHITE)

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
	if fino:
		_guarda_rampa(Vector3(x1 - 0.04, 0.0, z0 + 0.3), Vector3(x1 - 0.04, topo, za), 1.0, "metal", Color(0.32, 0.33, 0.34))
		corrimao(Vector3(x1 - 0.04, topo, za), Vector3(x1 - 0.04, topo, za + 1.0), 1.0, true, "metal", Color(0.32, 0.33, 0.34))
	else:
		corrimao(Vector3(x1, 0.0, z0 + 0.3), Vector3(x1, topo, za), 1.0, false)
		corrimao(Vector3(x1, topo, za), Vector3(x1, topo, za + 1.0))

## varanda na frente (deque, colunas e telhado); bal = telhado vira sacada do 2º andar com guarda-corpo
func varanda(vr: float, bal: bool, cfg: Dictionary) -> void:
	var z0 := hd
	var z1 := hd + vr
	var deck := "piso_madeira" if ext == "madeira" or ext == "adobe" else ("ceramica" if ext != "concreto" else "concreto")
	var dk := Color(0.92, 0.9, 0.86)
	bx(["concreto", "concreto", "concreto", "concreto", deck, "concreto"], Vector3(-hw, gy - 1.6, z0), Vector3(hw, 0.0, z1), true, dk)
	# degrau na frente toda
	bx(_w6("concreto"), Vector3(-hw + 0.3, gy - 1.6, z1), Vector3(hw - 0.3, -0.2, z1 + 0.45), true, Color(0.86, 0.84, 0.8))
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
	if fino:
		_acabamento_duas(topo, m, ov, yr, ye)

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

# ================================================================ acabamento das casas ("fino")
## paletas (a cor do vértice multiplica a textura: reboco é cinza ~0,86; adobe e tijolo já vêm coloridos)
const REBOCO_CORES := [Color(1.0, 0.93, 0.78), Color(0.93, 0.81, 0.64), Color(0.99, 0.8, 0.63), Color(0.86, 0.56, 0.42),
	Color(0.98, 0.73, 0.64), Color(1.0, 0.88, 0.6), Color(0.92, 0.72, 0.45), Color(0.78, 0.82, 0.7), Color(0.78, 0.86, 0.88),
	Color(1.0, 0.99, 0.95), Color(0.92, 0.72, 0.68), Color(0.82, 0.92, 0.8), Color(0.9, 0.88, 0.84), Color(0.66, 0.84, 0.8)]
const ADOBE_CORES := [Color(1, 1, 1), Color(1.0, 0.93, 0.88), Color(0.94, 0.88, 0.82), Color(1.0, 0.97, 0.9),
	Color(0.9, 0.8, 0.74), Color(1.0, 0.9, 0.8), Color(0.97, 0.94, 0.93)]
const TIJOLO_CORES := [Color(1, 1, 1), Color(0.92, 0.86, 0.82), Color(0.96, 0.9, 0.86), Color(0.86, 0.8, 0.78), Color(1.0, 0.94, 0.86)]
const TIJOLO_FRISO := [Color(0.97, 0.96, 0.93), Color(0.25, 0.36, 0.3), Color(0.36, 0.27, 0.21), Color(0.3, 0.31, 0.33)]
const MIL_CORES := [Color(0.95, 0.88, 0.72), Color(1.0, 0.96, 0.86), Color(0.88, 0.9, 0.8), Color(0.9, 0.86, 0.76)]
const FRISO_CLARO := [Color(1, 1, 1), Color(0.98, 0.95, 0.88), Color(0.95, 0.92, 0.85)]
const FRISO_COR := [Color(0.62, 0.3, 0.22), Color(0.32, 0.5, 0.55), Color(0.36, 0.45, 0.3), Color(0.55, 0.38, 0.25),
	Color(0.78, 0.6, 0.3), Color(0.3, 0.38, 0.55), Color(0.5, 0.22, 0.2)]
const TURQUESA := [Color(0.3, 0.62, 0.64), Color(0.26, 0.45, 0.66), Color(0.42, 0.6, 0.45), Color(0.62, 0.3, 0.24)]
const INT_CORES := [Color(1, 1, 1), Color(1.0, 0.97, 0.9), Color(1.0, 0.95, 0.8), Color(0.92, 0.98, 0.9), Color(0.9, 0.95, 1.0),
	Color(1.0, 0.92, 0.88), Color(1.0, 0.92, 0.82), Color(0.96, 0.96, 0.92)]
const BARRA_CORES := [Color(0.58, 0.7, 0.64), Color(0.55, 0.64, 0.78), Color(0.8, 0.64, 0.46), Color(0.74, 0.5, 0.44),
	Color(0.66, 0.74, 0.6), Color(0.8, 0.76, 0.6)]
const VENEZ_FINO := [Color(0.38, 0.62, 0.66), Color(0.3, 0.45, 0.62), Color(0.42, 0.56, 0.36), Color(0.68, 0.36, 0.26),
	Color(0.95, 0.95, 0.92), Color(0.5, 0.38, 0.28), Color(0.78, 0.66, 0.38)]
const UV_GRELHA := Rect2(0.629, 0.129, 0.117, 0.117)       # atlas "detalhes": grelha de aletas (frente do ar-condicionado)
const UV_VENTOINHA := Rect2(0.629, 0.004, 0.117, 0.117)    # atlas "detalhes": ventilador da condensadora

## escolhas de cor e de enfeite do prédio (sorteio "rdeco": não mexe no rng das portas, janelas, móveis e loot)
func _paleta(cfg: Dictionary, tel: String) -> void:
	rdeco.seed = int(b.seed) * 7919 + 101
	var tp := String(b.tipo)
	var est := String(b.est)
	var mil := tp in ["qg", "quartel", "alojamento", "torre_controle"]
	vari = {"canto": false, "vigas": false, "vx": [], "canales": 0, "parapeito": 0, "soco": -1.0, "suj": rdeco.randf_range(0.9, 1.3),
		"jan": "simples", "cruz": false, "ac": 0.0, "grade": bool(cfg.get("grade", false)), "luz": rdeco.randf() < 0.5,
		"marquise": 0, "cimalha": false, "faixa": false, "fachada": 0.0, "teto": [], "barra": rdeco.randf() < 0.35}
	c_suj = Color(0.8, 0.66, 0.55).lerp(Color(0.68, 0.54, 0.44), rdeco.randf())
	c_int = INT_CORES[rdeco.randi() % INT_CORES.size()]
	c_barra = BARRA_CORES[rdeco.randi() % BARRA_CORES.size()]
	m_verga = "concreto"
	c_verga = Color(0.92, 0.9, 0.86)
	c_guarn = Color(0.95, 0.93, 0.88)
	c_base = Color(0.8, 0.78, 0.74)
	var teto: Array = []
	match est:
		"adobe":
			c_ext = _tom(ADOBE_CORES[rdeco.randi() % ADOBE_CORES.size()], 0.03)
			vari.canto = rdeco.randf() < 0.85
			vari.vigas = rdeco.randf() < 0.8
			vari.canales = 2 + rdeco.randi() % 2
			vari.parapeito = 2 if rdeco.randf() < 0.35 else 0
			vari.jan = "madeira"
			vari.cruz = rdeco.randf() < 0.5
			vari.ac = 0.1
			vari.suj = rdeco.randf_range(1.1, 1.5)
			var tq := rdeco.randf() < 0.35
			mold = "madeira_escura"
			c_mold = Color.WHITE
			if tq:
				mold = "pintura"
				c_mold = TURQUESA[rdeco.randi() % TURQUESA.size()]
			c_jan = c_mold if tq else VENEZ_FINO[rdeco.randi() % VENEZ_FINO.size()]
			jan.ven = rdeco.randf() < (0.75 if tq else 0.35)
			m_verga = "madeira_escura"
			c_verga = Color.WHITE
			var sp := rdeco.randf_range(0.85, 1.15)
			var nv := maxi(2, int((w - 1.1) / sp))
			var vx: Array = []
			for i in nv:
				vx.append(-hw + 0.55 + (w - 1.1) * (i + 0.5) / nv)
			vari.vx = vx
			teto = _sorteia({"chamine": 0.45, "cooler": 0.4, "antena": 0.35, "respiro": 0.5})
		"reboco":
			c_ext = _tom(REBOCO_CORES[rdeco.randi() % REBOCO_CORES.size()], 0.025)
			var lum := c_ext.r * 0.3 + c_ext.g * 0.59 + c_ext.b * 0.11
			mold = "pintura"
			if lum > 0.84 and rdeco.randf() < 0.7:
				c_mold = FRISO_COR[rdeco.randi() % FRISO_COR.size()]
			elif rdeco.randf() < 0.75:
				c_mold = FRISO_CLARO[rdeco.randi() % FRISO_CLARO.size()]
			else:
				c_mold = Color(c_ext.r * 0.72, c_ext.g * 0.7, c_ext.b * 0.68)
			c_guarn = c_mold
			c_base = Color(c_ext.r * 0.7, c_ext.g * 0.66, c_ext.b * 0.62) if rdeco.randf() < 0.6 else _escurece(c_mold, 0.85)
			vari.soco = rdeco.randf_range(0.1, 0.35) if rdeco.randf() < 0.8 else -1.0
			var r := rdeco.randf()
			vari.jan = "larga" if r < 0.35 else ("verga" if r < 0.65 else "simples")
			vari.cruz = rdeco.randf() < 0.3
			vari.ac = 0.18
			vari.marquise = 1 if rdeco.randf() < 0.4 else 0
			vari.cimalha = rdeco.randf() < 0.75
			vari.faixa = n >= 2 and rdeco.randf() < 0.75
			vari.parapeito = 1 if rdeco.randf() < 0.3 else 0
			vari.canales = 2 if rdeco.randf() < 0.2 else 0
			c_jan = VENEZ_FINO[rdeco.randi() % VENEZ_FINO.size()]
			jan.ven = rdeco.randf() < 0.6
			teto = _sorteia({"antena": 0.5, "respiro": 0.4, "cooler": 0.15})
		"tijolo":
			c_ext = _tom(TIJOLO_CORES[rdeco.randi() % TIJOLO_CORES.size()], 0.02)
			mold = "pintura"
			c_mold = TIJOLO_FRISO[rdeco.randi() % TIJOLO_FRISO.size()]
			c_guarn = Color(0.9, 0.89, 0.86)
			c_base = Color(0.8, 0.79, 0.76)
			vari.soco = 0.06
			vari.jan = "concreto"
			vari.cruz = rdeco.randf() < 0.55
			vari.ac = 0.15
			vari.marquise = 1 if rdeco.randf() < 0.35 else 0
			vari.cimalha = rdeco.randf() < 0.8
			vari.faixa = n >= 2
			vari.parapeito = 1 if rdeco.randf() < 0.25 else 0
			teto = _sorteia({"antena": 0.5, "chamine": 0.3, "respiro": 0.4})
		"madeira":
			c_ext = _tom(Color(0.86, 0.88, 0.7) if mil else c_ext, 0.03)
			mold = "pintura"
			c_mold = FRISO_CLARO[rdeco.randi() % FRISO_CLARO.size()]
			c_guarn = c_mold
			m_verga = "madeira"
			c_verga = c_mold
			vari.soco = 0.0
			vari.jan = "tabua"
			vari.ac = 0.3 if mil else 0.12
			c_jan = VENEZ_FINO[rdeco.randi() % VENEZ_FINO.size()]
			teto = _sorteia({"chamine": 0.5, "antena": 0.4})
		"concreto":
			c_ext = _tom(MIL_CORES[rdeco.randi() % MIL_CORES.size()] if mil else CONCRETO_T[rdeco.randi() % CONCRETO_T.size()], 0.02)
			mold = "metal"
			c_mold = Color(0.5, 0.54, 0.46) if mil else Color(0.7, 0.72, 0.72)
			c_guarn = Color(0.9, 0.88, 0.82)
			c_verga = Color(0.86, 0.85, 0.8)
			c_base = Color(0.42, 0.46, 0.36) if mil else Color(0.58, 0.58, 0.56)
			vari.soco = 0.45 if mil else 0.1
			vari.jan = "brise" if rdeco.randf() < 0.6 else "simples"
			vari.ac = 0.3
			vari.marquise = 1
			vari.faixa = n >= 2
			teto = _sorteia({"radio": 0.7 if mil else 0.3, "condensador": 0.7, "respiro": 0.4})
	match tp:
		"loja", "mercado", "lanchonete":
			if n == 1:
				vari.fachada = rdeco.randf_range(1.0, 1.5)
			vari.ac = 0.3
			teto.append("condensador")
		"loja_posto":
			c_ext = Color(0.98, 0.97, 0.95)
			c_guarn = Color(0.72, 0.14, 0.12)
			c_mold = c_guarn
			c_base = c_guarn
			vari.soco = 0.3
			vari.jan = "larga"
			teto.append("condensador")
		"banco":
			vari.grade = true
			vari.cimalha = true
			vari.ac = 0.35
			teto.append("condensador")
		"prefeitura":
			vari.cimalha = true
			vari.faixa = true
			vari.jan = "larga"
		"hotel", "pousada", "escritorio", "qg":
			vari.ac = 0.35
	if mil:
		vari.luz = true
	vari.teto = teto
	if b.has("seed_cor"):
		_cor_gemeo()

## gêmeo do outro lado do mapa ("seed_cor" no layout): a mesma seed dá a mesma geometria e enfeites; aqui só as cores
## mudam, com um sorteio à parte (o rdeco segue igual, para os enfeites que vêm depois continuarem iguais aos do gêmeo)
func _cor_gemeo() -> void:
	var rc := RandomNumberGenerator.new()
	rc.seed = int(b.seed_cor)
	var velho := c_ext
	for tentativa in 6:
		match String(b.est):
			"reboco":
				c_ext = REBOCO_CORES[rc.randi() % REBOCO_CORES.size()]
				var lum := c_ext.r * 0.3 + c_ext.g * 0.59 + c_ext.b * 0.11
				c_mold = FRISO_COR[rc.randi() % FRISO_COR.size()] if lum > 0.84 else FRISO_CLARO[rc.randi() % FRISO_CLARO.size()]
				c_guarn = c_mold
				c_base = Color(c_ext.r * 0.7, c_ext.g * 0.66, c_ext.b * 0.62)
				c_jan = VENEZ_FINO[rc.randi() % VENEZ_FINO.size()]
			"tijolo":
				c_ext = TIJOLO_CORES[rc.randi() % TIJOLO_CORES.size()]
				c_mold = TIJOLO_FRISO[rc.randi() % TIJOLO_FRISO.size()]
			"madeira":
				c_mold = FRISO_CLARO[rc.randi() % FRISO_CLARO.size()]
				c_guarn = c_mold
				c_verga = c_mold
				c_jan = VENEZ_FINO[rc.randi() % VENEZ_FINO.size()]
				break
			_:
				break
		if Vector3(c_ext.r - velho.r, c_ext.g - velho.g, c_ext.b - velho.b).length() > 0.06:
			break
	c_int = INT_CORES[rc.randi() % INT_CORES.size()]

## itens sorteados {nome: chance} (na ordem do dicionário)
func _sorteia(p: Dictionary) -> Array:
	var out: Array = []
	for k in p:
		if rdeco.randf() < float(p[k]):
			out.append(k)
	return out

## a cor com um tom diferente por prédio (vizinhos não saem iguais)
func _tom(c: Color, j: float) -> Color:
	var k := 1.0 + rdeco.randf_range(-j, j)
	return Color(clampf(c.r * k * (1.0 + rdeco.randf_range(-j, j) * 0.5), 0.0, 1.0), clampf(c.g * k * (1.0 + rdeco.randf_range(-j, j) * 0.5), 0.0, 1.0),
		clampf(c.b * k * (1.0 + rdeco.randf_range(-j, j) * 0.5), 0.0, 1.0))

static func _escurece(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k)

## multiplicador da sujeira que sobe do chão na altura y (local)
func _suja_k(y: float) -> Color:
	var t := clampf((y - gy) / maxf(float(vari.suj), 0.05), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	return Color(lerpf(c_suj.r, 1.0, t), lerpf(c_suj.g, 1.0, t), lerpf(c_suj.b, 1.0, t))

## bit (kit F_*) da face de uma peça colada na parede que fica virada para dentro dela
static func _bit_dentro(ax: int, s: float) -> int:
	if ax == 0:
		return 8 if s > 0.0 else 4
	return 2 if s > 0.0 else 1

## índice (ordem px, nx, pz, nz) da face virada para fora da parede
static func _face_fora(ax: int, s: float) -> int:
	if ax == 0:
		return 2 if s > 0.0 else 3
	return 0 if s > 0.0 else 1

## pedaços livres de [a0, a1] tirando os intervalos (Vector2) dados
static func _livres(a0: float, a1: float, tira: Array) -> Array:
	var out: Array = [Vector2(a0, a1)]
	for t in tira:
		var tv: Vector2 = t
		var nv: Array = []
		for l in out:
			var lv: Vector2 = l
			if tv.y <= lv.x or tv.x >= lv.y:
				nv.append(lv)
				continue
			if tv.x > lv.x + 0.02:
				nv.append(Vector2(lv.x, tv.x))
			if tv.y < lv.y - 0.02:
				nv.append(Vector2(tv.y, lv.y))
		out = nv
	return out

## faixa (decalque, a mesma textura da parede) colada numa face: a0..a1 ao longo, ya..yb, "off" = afastamento do centro
## da parede (o sinal é o lado); cor embaixo cb e em cima ct (sujeira, escorridos, barra)
func _faixa_parede(m: String, ax: int, pc: float, off: float, a0: float, a1: float, ya: float, yb: float, cb: Color, ct: Color, deg := 1) -> void:
	if a1 - a0 < 0.03 or yb - ya < 0.02:
		return
	var nl := Vector3(0, 0, signf(off)) if ax == 0 else Vector3(signf(off), 0, 0)
	K.face_cv(K.decal(m, deg), P(_pp(ax, pc, a0, ya, off)), P(_pp(ax, pc, a1, ya, off)), P(_pp(ax, pc, a1, yb, off)),
		P(_pp(ax, pc, a0, yb, off)), (T.basis * nl).normalized(), cb, cb, ct, ct)

## até onde uma mancha pode descer na fachada (ax, fora) sem passar por cima de um vão: o y de baixo
func _livre_abaixo(ax: int, fora: int, a0: float, a1: float, ytop: float, ybot: float) -> float:
	var yb := ybot
	for reg in paredes_reg:
		if int(reg.ax) != ax or int(reg.fora) != fora or bool(reg.para):
			continue
		var y0: float = reg.y0
		for v in reg.vaos:
			var vc: float = v.c
			var vw: float = v.w
			if a1 < vc - vw * 0.5 - 0.12 or a0 > vc + vw * 0.5 + 0.12:
				continue
			var vt := y0 + float(v.t) + 0.25
			if vt < ytop and vt > yb:
				yb = vt
	return yb

## pedaço [a0, a1] x [ya, yb] da face de fora sem vão (com moldura e veneziana aberta) nem outro enfeite
func _parede_livre(reg: Dictionary, a0: float, a1: float, ya: float, yb: float) -> bool:
	if a0 < float(reg.ea0) + 0.12 or a1 > float(reg.ea1) - 0.12:
		return false
	var y0: float = reg.y0
	for v in reg.vaos:
		var vw: float = v.w
		var vc: float = v.c
		var mg := 0.16
		if String(v.tipo) == "janela" and bool(jan.ven):
			mg = vw * 0.5 + 0.06
		if a1 > vc - vw * 0.5 - mg and a0 < vc + vw * 0.5 + mg and yb > y0 + float(v.b) - 0.15 and ya < y0 + float(v.t) + 0.3:
			return false
	for o in reg.get("occ", []):
		if (o as Rect2).intersects(Rect2(a0, ya, a1 - a0, yb - ya)):
			return false
	return true

## platibanda das casas com laje: parapeito do material de fora, arremate por estilo, cimalha e faixas, frontão ou
## degraus na frente (fachada falsa no comércio), vigas redondas e canaletas (adobe), guarda-corpo do terraço
func _platibanda(topo: float, terraco: bool, lane: Rect2) -> void:
	K.alvo = "pred"
	var y1 := topo + PARA
	var rc := EP if bool(vari.canto) else 0.0
	var ef := b.has("escada_fora")
	var gc := hd - EP - 0.9             # vão na direita: chegada da escada de fora
	var vl := []
	if ef:
		vl.append({"c": gc, "w": 1.3, "b": 0.0, "t": PARA + 0.1, "tipo": "vao"})
	var hf: float = vari.fachada
	var yf := y1 + hf
	parede(0, hd - EP * 0.5, -hw + rc, hw - rc, topo, yf, EP, 1, [], ext, ext, c_ext, c_ext)
	parede(0, -hd + EP * 0.5, -hw + rc, hw - rc, topo, y1, EP, -1, [], ext, ext, c_ext, c_ext)
	parede(1, -hw + EP * 0.5, -hd + EP, hd - EP, topo, y1, EP, -1, [], ext, ext, c_ext, c_ext)
	parede(1, hw - EP * 0.5, -hd + EP, hd - EP, topo, y1, EP, 1, vl, ext, ext, c_ext, c_ext)
	# frontão / degraus no meio da frente (a fachada falsa tem sempre o meio mais alto)
	var degs: Array = []
	match int(vari.parapeito):
		1:
			degs.append([clampf(w * 0.2, 1.2, 3.0), rdeco.randf_range(0.35, 0.6)])
		2:
			degs.append([w * 0.28, rdeco.randf_range(0.18, 0.28)])
			degs.append([w * 0.13, rdeco.randf_range(0.42, 0.6)])
	if hf > 0.0:
		degs = [[clampf(w * 0.22, 1.5, 3.5), rdeco.randf_range(0.35, 0.55)]]
	var ya := yf
	for dg in degs:
		var hx: float = dg[0]
		var yb := yf + float(dg[1])
		bx(_w6(ext), Vector3(-hx, ya, hd - EP), Vector3(hx, yb, hd), true, c_ext, {"skip": 32})
		paredes_reg.append({"ax": 0, "pc": hd - EP * 0.5, "a0": -hx, "a1": hx, "y0": ya, "y1": yb, "esp": EP, "fora": 1,
			"vaos": [], "me": ext, "cf": c_ext, "para": true})
		ya = yb
	# arremate do topo do parapeito
	var cap_m := ""
	var cap_c := Color(0.92, 0.9, 0.86)
	var o := 0.05
	var ch := 0.08
	match String(b.est):
		"reboco":
			cap_m = "concreto" if rdeco.randf() < 0.5 else "pintura"
			if cap_m == "pintura":
				cap_c = c_mold
		"tijolo":
			cap_m = "concreto"
			cap_c = Color(0.88, 0.87, 0.84)
		"concreto":
			cap_m = "metal"
			cap_c = Color(0.62, 0.63, 0.62)
			o = 0.03
			ch = 0.05
	if cap_m != "":
		var cw := _w6(cap_m)
		if degs.size() > 0:
			var hx0: float = degs[0][0]
			var yd := yf + float(degs[0][1])
			bx(cw, Vector3(-hw - o, yf, hd - EP - o), Vector3(-hx0, yf + ch, hd + o), false, cap_c)
			bx(cw, Vector3(hx0, yf, hd - EP - o), Vector3(hw + o, yf + ch, hd + o), false, cap_c)
			bx(cw, Vector3(-hx0 - o, yd, hd - EP - o), Vector3(hx0 + o, yd + ch, hd + o), false, cap_c)
		else:
			bx(cw, Vector3(-hw - o, yf, hd - EP - o), Vector3(hw + o, yf + ch, hd + o), false, cap_c)
		bx(cw, Vector3(-hw - o, y1, -hd - o), Vector3(hw + o, y1 + ch, -hd + EP + o), false, cap_c)
		var zl1 := hd - EP - (0.0 if hf > 0.0 else o)
		bx(cw, Vector3(-hw - o, y1, -hd + EP + o), Vector3(-hw + EP + o, y1 + ch, zl1), false, cap_c)
		if ef:
			bx(cw, Vector3(hw - EP - o, y1, -hd + EP + o), Vector3(hw + o, y1 + ch, gc - 0.65), false, cap_c)
			bx(cw, Vector3(hw - EP - o, y1, gc + 0.65), Vector3(hw + o, y1 + ch, zl1), false, cap_c)
		else:
			bx(cw, Vector3(hw - EP - o, y1, -hd + EP + o), Vector3(hw + o, y1 + ch, zl1), false, cap_c)
	# cimalha na linha da laje
	if bool(vari.cimalha) and rc <= 0.0:
		var cm := "pintura" if String(b.est) == "reboco" else "concreto"
		_faixa_volta(topo - 0.2, topo - 0.03, 0.05, cm, c_mold if cm == "pintura" else c_verga)
	# vigas redondas saindo da frente e dos fundos (adobe), na altura do forro
	if bool(vari.vigas):
		var vr := float(b.get("varanda", 0.0))
		for s in [1.0, -1.0]:
			if s > 0.0 and vr > 0.5 and n == 1:
				continue
			for xv in vari.vx:
				var zf: float = s * hd
				var yv := topo - 0.28
				K.tubo("madeira_escura", P(Vector3(xv, yv, zf - s * 0.06)), P(Vector3(xv, yv + rdeco.randf_range(-0.02, 0.02), zf + s * rdeco.randf_range(0.3, 0.55))),
					rdeco.randf_range(0.075, 0.1), 6)
	# canaletas escoando a laje (com a mancha escorrida na parede)
	var nc: int = vari.canales
	if nc > 0:
		var cands: Array = [[0, -w * 0.25], [1, -hd * 0.3], [0, w * 0.25]]
		if not ef:
			cands.append([2, -hd * 0.3])
		for i in mini(nc, cands.size()):
			var cd: Array = cands[i]
			_canal(int(cd[0]), float(cd[1]), topo)
	# buraco da escada que chega na laje: guarda-corpo e loot
	if terraco:
		var h := lane
		var yy := topo
		var gm := "madeira_escura" if ext == "adobe" else "metal"
		var gcor := Color.WHITE if gm == "madeira_escura" else Color(0.3, 0.31, 0.32)
		corrimao(Vector3(h.position.x, yy, h.end.y), Vector3(h.end.x, yy, h.end.y), 1.0, true, gm, gcor)
		if (n % 2) == 0:
			corrimao(Vector3(h.end.x, yy, h.position.y), Vector3(h.end.x, yy, h.end.y), 1.0, true, gm, gcor)
			corrimao(Vector3(h.position.x, yy, h.position.y), Vector3(h.end.x, yy, h.position.y), 1.0, false, gm, gcor)
		else:
			corrimao(Vector3(h.position.x, yy, h.position.y), Vector3(h.position.x, yy, h.end.y), 1.0, true, gm, gcor)
		_loot(Vector3(h.end.x + 1.2, topo, h.end.y + 1.5))
		teto_ocup.append(h.grow(0.5))
		teto_ocup.append(Rect2(h.end.x + 0.6, h.end.y + 0.9, 1.2, 1.2))

## faixa saliente em volta do prédio (cimalha na linha da laje, faixa entre os andares)
func _faixa_volta(ya: float, yb: float, o: float, m: String, c: Color) -> void:
	var cw := _w6(m)
	bx(cw, Vector3(-hw - o, ya, hd), Vector3(hw + o, yb, hd + o), false, c, {"skip": 8})
	bx(cw, Vector3(-hw - o, ya, -hd - o), Vector3(hw + o, yb, -hd), false, c, {"skip": 4})
	bx(cw, Vector3(-hw - o, ya, -hd), Vector3(-hw, yb, hd), false, c, {"skip": 1 | 4 | 8})
	if b.has("escada_fora"):
		# corta no patamar da escada de fora
		var za: float = _plan.get("ef_za", hd)
		bx(cw, Vector3(hw, ya, -hd), Vector3(hw + o, yb, za - 0.02), false, c, {"skip": 2 | 4 | 8})
		if za + 1.02 < hd:
			bx(cw, Vector3(hw, ya, za + 1.02), Vector3(hw + o, yb, hd), false, c, {"skip": 2 | 4 | 8})
	else:
		bx(cw, Vector3(hw, ya, -hd), Vector3(hw + o, yb, hd), false, c, {"skip": 2 | 4 | 8})

## canaleta de escoar a laje (atravessa o parapeito) e a mancha escorrida na parede embaixo dela
func _canal(lado: int, a: float, topo: float) -> void:
	var L := rdeco.randf_range(0.45, 0.65)
	var y0 := topo + 0.02
	var y1 := topo + 0.17
	var cm := "madeira_escura" if ext == "adobe" else "metal"
	var cc := Color.WHITE if cm == "madeira_escura" else Color(0.6, 0.6, 0.58)
	var ax := 0
	var pc := 0.0
	var s := 1.0
	match lado:
		0:
			bx(_w6(cm), Vector3(a - 0.1, y0, -hd - L), Vector3(a + 0.1, y1, -hd + EP + 0.02), false, cc)
			pc = -hd + EP * 0.5
			s = -1.0
		1:
			bx(_w6(cm), Vector3(-hw - L, y0, a - 0.1), Vector3(-hw + EP + 0.02, y1, a + 0.1), false, cc)
			ax = 1
			pc = -hw + EP * 0.5
			s = -1.0
		_:
			bx(_w6(cm), Vector3(hw - EP - 0.02, y0, a - 0.1), Vector3(hw + L, y1, a + 0.1), false, cc)
			ax = 1
			pc = hw - EP * 0.5
	var yz := _livre_abaixo(ax, int(s), a - 0.12, a + 0.12, topo, maxf(topo - rdeco.randf_range(1.2, 2.2), 0.3))
	_faixa_parede(ext, ax, pc, s * (EP * 0.5 + 0.003), a - 0.12, a + 0.12, yz, topo, c_ext, _escurece(c_ext, 0.74), 3)

## coisas em cima da laje, fora do caminho da escada e do loot: caixa d'água, climatizador, antena, chaminé, respiro,
## condensadora, mastro de rádio
func _coisas_telhado(topo: float, caixa: bool) -> void:
	K.alvo = "pred"
	var x0 := -hw + EP + 0.35
	var x1 := hw - EP - 0.35
	var z0 := -hd + EP + 0.35
	var z1 := hd - EP - 0.35
	var itens: Array = []
	if caixa:
		itens.append("caixa")
	itens.append_array(vari.teto)
	for it in itens:
		var nome := String(it)
		var tam := Vector2(0.6, 0.6)
		match nome:
			"caixa":
				tam = Vector2(1.7, 1.7)
			"cooler":
				tam = Vector2(1.2, 1.5)
			"condensador":
				tam = Vector2(1.1, 0.8)
			"chamine", "antena", "radio":
				tam = Vector2(0.8, 0.8)
		if x1 - x0 < tam.x + 0.1 or z1 - z0 < tam.y + 0.1:
			continue
		for tent in 14:
			var cx := rdeco.randf_range(x0 + tam.x * 0.5, x1 - tam.x * 0.5)
			var cz := rdeco.randf_range(z0 + tam.y * 0.5, z1 - tam.y * 0.5)
			if tent < 8 and nome in ["caixa", "cooler", "condensador"]:
				cz = rdeco.randf_range(z0 + tam.y * 0.5, lerpf(z0 + tam.y * 0.5, z1 - tam.y * 0.5, 0.5))
			var r := Rect2(cx - tam.x * 0.5, cz - tam.y * 0.5, tam.x, tam.y)
			var ok := true
			for oc in teto_ocup:
				if (oc as Rect2).intersects(r.grow(0.25)):
					ok = false
					break
			if not ok:
				continue
			teto_ocup.append(r)
			_coisa_telhado(nome, Vector3(cx, topo, cz))
			break

func _coisa_telhado(nome: String, c: Vector3) -> void:
	match nome:
		"caixa":
			# caixa d'água de polietileno em dois calços de concreto
			var cor := Color(0.22, 0.42, 0.62) if rdeco.randf() < 0.75 else Color(0.85, 0.85, 0.82)
			bx(_w6("concreto"), c + Vector3(-0.75, 0, -0.55), c + Vector3(0.75, 0.25, -0.35), false, Color(0.8, 0.78, 0.74))
			bx(_w6("concreto"), c + Vector3(-0.75, 0, 0.35), c + Vector3(0.75, 0.25, 0.55), false, Color(0.8, 0.78, 0.74))
			K.cilindro("plastico", P(c + Vector3(0, 0.25, 0)), 0.72, 0.8, 12, cor, false)
			K.cilindro("plastico", P(c + Vector3(0, 1.05, 0)), 0.75, 0.2, 12, Color(minf(cor.r * 1.1, 1.0), minf(cor.g * 1.1, 1.0), minf(cor.b * 1.1, 1.0)), true, 0.3)
			_col(c + Vector3(-0.75, 0, -0.75), c + Vector3(0.75, 1.25, 0.75))
		"cooler":
			# climatizador evaporativo (venezianas dos lados) num estrado, e o duto entrando na laje
			var cc := Color(0.82, 0.8, 0.74)
			bx(_w6("metal_escuro"), c + Vector3(-0.5, 0, -0.62), c + Vector3(0.5, 0.25, 0.38), false, Color(0.4, 0.4, 0.4))
			bx(["ripas", "ripas", "ripas", "ripas", "metal", "metal"], c + Vector3(-0.47, 0.25, -0.6), c + Vector3(0.47, 1.05, 0.36), false, cc)
			bx(_w6("metal"), c + Vector3(-0.52, 1.05, -0.65), c + Vector3(0.52, 1.12, 0.41), false, cc)
			bx(_w6("metal"), c + Vector3(-0.22, 0.0, 0.36), c + Vector3(0.22, 0.75, 0.72), false, Color(0.72, 0.72, 0.7))
			_col(c + Vector3(-0.5, 0, -0.65), c + Vector3(0.5, 1.12, 0.72))
		"antena":
			# antena de TV: mastro e espinha com os elementos
			var hm := rdeco.randf_range(2.0, 3.0)
			var cm := Color(0.62, 0.62, 0.62)
			bx(_w6("metal_escuro"), c + Vector3(-0.12, 0, -0.12), c + Vector3(0.12, 0.05, 0.12), false)
			bx(_w6("metal"), c + Vector3(-0.025, 0, -0.025), c + Vector3(0.025, hm, 0.025), false, cm)
			var an := rdeco.randf() * TAU
			var dv := Vector3(cos(an), 0, sin(an))
			var lt := Vector3(-dv.z, 0, dv.x)
			var q := c + Vector3(0, hm - 0.15, 0)
			K.viga("metal", P(q - dv * 0.6), P(q + dv * 0.7), 0.025, 0.025, cm)
			for i in 5:
				var qi := q + dv * (-0.5 + i * 0.28)
				var L := 0.55 - i * 0.07
				K.viga("metal", P(qi - lt * L * 0.5), P(qi + lt * L * 0.5), 0.015, 0.015, cm)
		"chamine":
			if ext == "adobe":
				bx(_w6("adobe"), c + Vector3(-0.32, 0, -0.32), c + Vector3(0.32, 0.95, 0.32), true, _escurece(c_ext, 0.97))
				bx(_w6("adobe"), c + Vector3(-0.26, 0.95, -0.26), c + Vector3(0.26, 1.1, 0.26), false, c_ext)
				bx(_w6("metal_escuro"), c + Vector3(-0.14, 1.1, -0.14), c + Vector3(0.14, 1.112, 0.14), false, Color(0.15, 0.14, 0.13))
			else:
				bx(_w6("tijolo"), c + Vector3(-0.3, 0, -0.3), c + Vector3(0.3, 1.2, 0.3), true)
				bx(_w6("concreto"), c + Vector3(-0.36, 1.2, -0.36), c + Vector3(0.36, 1.28, 0.36), false, Color(0.82, 0.8, 0.76))
				K.tubo("metal_escuro", P(c + Vector3(0, 1.28, 0)), P(c + Vector3(0, 1.55, 0)), 0.08, 6)
		"respiro":
			K.tubo("plastico", P(c), P(c + Vector3(0, 0.55, 0)), 0.05, 6, Color(0.82, 0.8, 0.76), false)
			K.cilindro("plastico", P(c + Vector3(0, 0.55, 0)), 0.09, 0.07, 6, Color(0.75, 0.73, 0.7))
		"condensador":
			# condensadora de ar (ventilador na frente) em calços
			bx(_w6("concreto"), c + Vector3(-0.45, 0, -0.3), c + Vector3(0.45, 0.08, 0.3), false, Color(0.75, 0.74, 0.7))
			bx(["pintura", "pintura", "detalhes", "pintura", "pintura", "pintura"], c + Vector3(-0.38, 0.08, -0.25), c + Vector3(0.38, 0.78, 0.25), true,
				Color(0.88, 0.87, 0.84), {"uvr": UV_VENTOINHA})
		"radio":
			# mastro de rádio com a luz vermelha no alto
			var hm := rdeco.randf_range(4.0, 6.0)
			bx(_w6("concreto"), c + Vector3(-0.3, 0, -0.3), c + Vector3(0.3, 0.2, 0.3), true, Color(0.8, 0.78, 0.74))
			K.tubo("metal", P(c + Vector3(0, 0.2, 0)), P(c + Vector3(0, hm, 0)), 0.05, 6, Color(0.7, 0.7, 0.7), false, 0.03)
			for k in 3:
				var yk := hm - 0.4 - k * 0.6
				K.viga("metal", P(c + Vector3(-0.45 + k * 0.1, yk, 0)), P(c + Vector3(0.45 - k * 0.1, yk, 0)), 0.02, 0.02, Color(0.7, 0.7, 0.7))
			K.cilindro("pintura", P(c + Vector3(0, hm, 0)), 0.06, 0.1, 6, Color(0.9, 0.15, 0.1))

## acabamento de fora (depois das paredes e do telhado): soco, sujeira subindo do chão, faixa escura embaixo do
## arremate, escorridos embaixo das janelas, ar-condicionado, luminária das portas, faixas entre os andares e cantos
## redondos do adobe
func _acabamento_ext(topo: float) -> void:
	K.alvo = "pred"
	var hs: float = vari.suj
	var ysoco: float = vari.soco
	var rc := EP if bool(vari.canto) else 0.0
	var ven := bool(jan.ven)
	for reg in paredes_reg:
		var fora: int = reg.fora
		if fora == 0:
			continue
		var ax: int = reg.ax
		var pc: float = reg.pc
		var esp: float = reg.esp
		var s := float(fora)
		var me: String = reg.me
		var cf: Color = reg.cf
		var y0: float = reg.y0
		var y1: float = reg.y1
		var a0: float = reg.a0
		var a1: float = reg.a1
		if ax == 1 and rc <= 0.0:
			a0 -= EP
			a1 += EP
		var off := s * (esp * 0.5 + 0.003)
		var vaos: Array = reg.vaos
		var occ: Array = []
		reg["occ"] = occ
		if ax == 1 and fora > 0 and b.has("escada_fora"):
			# escada de fora encostada nesta parede: nada de ar-condicionado nem luminária no caminho dela
			var ez0: float = _plan.get("ef_z0", -hd)
			var eza: float = _plan.get("ef_za", hd)
			occ.append(Rect2(ez0 - 0.5, -10.0, eza + 1.0 - ez0 + 1.0, 100.0))
		reg["ea0"] = a0
		reg["ea1"] = a1
		if bool(reg.para):
			# faixa escura embaixo do arremate (a chuva escorre do topo)
			var tira := []
			for v in vaos:
				tira.append(Vector2(float(v.c) - float(v.w) * 0.5, float(v.c) + float(v.w) * 0.5))
			for l in _livres(a0, a1, tira):
				var lv: Vector2 = l
				_faixa_parede(me, ax, pc, off, lv.x, lv.y, maxf(y0, y1 - 0.5), y1, cf, _escurece(cf, 0.8))
			continue
		var ylim := -100.0
		if y0 < 0.1:
			# sujeira subindo do chão e soco (só no térreo)
			var yb0 := maxf(ysoco, 0.0)
			var yb1 := gy + hs
			for v in vaos:
				if String(v.tipo) == "janela":
					yb1 = minf(yb1, y0 + float(v.b) - 0.1)
			var tira := []
			var tira_s := []
			for v in vaos:
				var c0 := float(v.c) - float(v.w) * 0.5
				var c1 := float(v.c) + float(v.w) * 0.5
				if float(v.b) < yb1 - y0:
					tira.append(Vector2(c0 - 0.01, c1 + 0.01))
				if float(v.b) < ysoco + 0.02:
					tira_s.append(Vector2(c0, c1))
			if yb1 > yb0 + 0.12:
				for l in _livres(a0, a1, tira):
					var lv: Vector2 = l
					_faixa_parede(me, ax, pc, off, lv.x, lv.y, yb0, yb1, cf * _suja_k(yb0), cf * _suja_k(yb1))
				ylim = yb1
			if ysoco >= 0.0:
				_soco(ax, pc, s, esp, a0, a1, tira_s, ysoco)
		# janelas: escorrido embaixo do peitoril e ar-condicionado do lado
		for v in vaos:
			if String(v.tipo) != "janela":
				continue
			var vc: float = v.c
			var vw: float = v.w
			var yb: float = y0 + float(v.b)
			var yt: float = y0 + float(v.t)
			var top := yb - 0.07
			var bot := maxf(top - rdeco.randf_range(0.45, 0.9), y0 + 0.08)
			if y0 < 0.1:
				bot = maxf(bot, maxf(ysoco, 0.0) + 0.05)
			if top - bot > 0.15:
				var cb := cf * _suja_k(bot) if bot < ylim else cf
				_faixa_parede(me, ax, pc, off, vc - vw * 0.42, vc + vw * 0.42, bot, top, cb, _escurece(cf, rdeco.randf_range(0.8, 0.9)), 2)
			if rdeco.randf() < float(vari.ac):
				var gap := (vw * 0.5 if ven else 0.0) + 0.18
				for lado in [1.0, -1.0]:
					var am: float = vc + float(lado) * (vw * 0.5 + gap + 0.31)
					var ya := yt - 0.5
					if _parede_livre(reg, am - 0.33, am + 0.33, ya - 0.9, yt):
						_ar_janela(ax, pc, s, esp, am, ya, yt - 0.08, me, cf, maxf(ylim, y0 + 0.08))
						occ.append(Rect2(am - 0.33, ya - 0.9, 0.66, 1.0))
						break
		# luminária do lado das portas de fora no térreo
		if y0 < 0.1:
			for v in vaos:
				if String(v.tipo) != "porta":
					continue
				var frente := ax == 0 and fora > 0
				if (frente and bool(vari.luz)) or (not frente and rdeco.randf() < 0.4):
					var vc: float = v.c
					var vw: float = v.w
					var yt: float = y0 + float(v.t)
					for lado in [1.0, -1.0]:
						var al: float = vc + float(lado) * (vw * 0.5 + 0.32)
						if _parede_livre(reg, al - 0.12, al + 0.12, yt - 0.5, yt):
							_luminaria(ax, pc, s, esp, al, yt - 0.45)
							occ.append(Rect2(al - 0.12, yt - 0.5, 0.24, 0.5))
							break
	# faixas entre os andares (reboco, tijolo, concreto)
	if bool(vari.faixa) and rc <= 0.0:
		var fm := "pintura" if String(b.est) == "reboco" else "concreto"
		for f in range(1, n):
			_faixa_volta(f * AND - 0.16, f * AND + 0.02, 0.035, fm, c_mold if fm == "pintura" else c_verga)
	if rc > 0.0:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_canto_redondo(float(sx), float(sz), topo + PARA)

## soco: barra de baixo da parede de fora (sai 2,5 cm), cortada nas portas, com a sujeira subindo do chão
func _soco(ax: int, pc: float, s: float, esp: float, a0: float, a1: float, tira: Array, ysoco: float) -> void:
	var fz := esp * 0.5
	var o := 0.025
	var m := "reboco" if ext == "reboco" else "concreto"
	for l in _livres(a0, a1, tira):
		var lv: Vector2 = l
		var u0 := lv.x
		var u1 := lv.y
		var sk := 32 | _bit_dentro(ax, s)
		if ax == 0:
			# frente e fundos passam do canto (cobrem a ponta do soco do lado)
			if absf(u0 - a0) < 0.01:
				u0 -= o
			if absf(u1 - a1) < 0.01:
				u1 += o
		else:
			if absf(u0 - a0) < 0.01:
				sk |= 8
			if absf(u1 - a1) < 0.01:
				sk |= 4
		bx(_w6(m), _pp(ax, pc, u0, gy - 0.1, s * fz), _pp(ax, pc, u1, ysoco, s * (fz + o)), false, c_base,
			{"skip": sk, "suj": [P(Vector3(0, gy, 0)).y, float(vari.suj), c_suj]})

## ar-condicionado de parede do lado da janela (grelha na frente), cantoneira e o pingo escorrido
func _ar_janela(ax: int, pc: float, s: float, esp: float, am: float, ya: float, yb: float, me: String, cf: Color, ymin: float) -> void:
	var fz := esp * 0.5
	var mats := _w6("pintura")
	mats[_face_fora(ax, s)] = "detalhes"
	bx(mats, _pp(ax, pc, am - 0.3, ya, s * (fz - 0.05)), _pp(ax, pc, am + 0.3, yb, s * (fz + 0.33)), false, Color(0.9, 0.89, 0.85),
		{"uvr": UV_GRELHA, "skip": _bit_dentro(ax, s)})
	bx(_w6("metal_escuro"), _pp(ax, pc, am - 0.26, ya - 0.04, s * fz), _pp(ax, pc, am + 0.26, ya, s * (fz + 0.3)), false, Color(0.4, 0.38, 0.36))
	var yz := _livre_abaixo(ax, int(s), am - 0.07, am + 0.07, ya - 0.04, maxf(ya - rdeco.randf_range(0.6, 1.1), ymin))
	_faixa_parede(me, ax, pc, s * (fz + 0.003), am - 0.07, am + 0.07, yz, ya - 0.04, cf, _escurece(cf, 0.72), 3)

## arandela do lado da porta
func _luminaria(ax: int, pc: float, s: float, esp: float, al: float, y: float) -> void:
	var fz := esp * 0.5
	bx(_w6("metal_escuro"), _pp(ax, pc, al - 0.06, y + 0.06, s * (fz - 0.01)), _pp(ax, pc, al + 0.06, y + 0.36, s * (fz + 0.03)), false,
		Color(0.35, 0.33, 0.3), {"skip": _bit_dentro(ax, s)})
	bx(_w6("pintura"), _pp(ax, pc, al - 0.075, y + 0.08, s * (fz + 0.03)), _pp(ax, pc, al + 0.075, y + 0.3, s * (fz + 0.18)), false, Color(1.0, 0.93, 0.72))
	bx(_w6("metal_escuro"), _pp(ax, pc, al - 0.095, y + 0.3, s * (fz + 0.02)), _pp(ax, pc, al + 0.095, y + 0.36, s * (fz + 0.2)), false, Color(0.3, 0.29, 0.27))

## canto arredondado do adobe: quarto de cilindro de raio EP no canto (sx, sz), do pé até ytop, com a sujeira de baixo
## e a faixa escura de cima nas cores dos vértices; colisão = o quadrado do canto
func _canto_redondo(sx: float, sz: float, ytop: float) -> void:
	var R := EP
	var cx := sx * (hw - R)
	var cz := sz * (hd - R)
	var t: Vector2 = K.MAT[ext].t
	# textura continuando a da frente (a emenda fica do lado)
	var nf := (T.basis * Vector3(0, 0, sz)).normalized()
	var u_f: float = K.uvw(ext, P(Vector3(cx, 0.0, sz * hd)), nf).x
	var du: float = (K.uvw(ext, P(Vector3(cx + sx * 0.1, 0.0, sz * hd)), nf).x - u_f) / 0.1
	var ys: Array = [0.0]
	var yd := gy + float(vari.suj)
	if yd > 0.2:
		ys.append(yd)
	if ytop - 0.5 > float(ys[ys.size() - 1]) + 0.2:
		ys.append(ytop - 0.5)
	ys.append(ytop)
	var up := (T.basis * Vector3.UP).normalized()
	var nseg := 4
	for i in nseg:
		var q0 := PI * 0.5 * (1.0 - float(i) / nseg)
		var q1 := PI * 0.5 * (1.0 - float(i + 1) / nseg)
		var d0 := Vector3(sx * cos(q0), 0.0, sz * sin(q0))
		var d1 := Vector3(sx * cos(q1), 0.0, sz * sin(q1))
		var u0: float = u_f + du * R * (PI * 0.5 - q0)
		var u1: float = u_f + du * R * (PI * 0.5 - q1)
		var n0 := (T.basis * d0).normalized()
		var n1 := (T.basis * d1).normalized()
		for k in ys.size() - 1:
			var ya: float = ys[k]
			var yb: float = ys[k + 1]
			var A := P(Vector3(cx + d0.x * R, ya, cz + d0.z * R))
			var B := P(Vector3(cx + d1.x * R, ya, cz + d1.z * R))
			var C := P(Vector3(cx + d1.x * R, yb, cz + d1.z * R))
			var D := P(Vector3(cx + d0.x * R, yb, cz + d0.z * R))
			var ca := _cor_canto(ya, ytop)
			var cb := _cor_canto(yb, ytop)
			K.quad_nc(ext, [A, B, C, D], [n0, n1, n1, n0], [Vector2(u0, -A.y / t.y), Vector2(u1, -B.y / t.y), Vector2(u1, -C.y / t.y), Vector2(u0, -D.y / t.y)],
				[ca, ca, cb, cb])
		K.tri_w(ext, P(Vector3(cx, ytop, cz)), P(Vector3(cx + d0.x * R, ytop, cz + d0.z * R)), P(Vector3(cx + d1.x * R, ytop, cz + d1.z * R)), up, c_ext)
	_col(Vector3(minf(cx, sx * hw), 0.0, minf(cz, sz * hd)), Vector3(maxf(cx, sx * hw), ytop, maxf(cz, sz * hd)))

func _cor_canto(y: float, ytop: float) -> Color:
	var c := c_ext * _suja_k(y)
	if y > ytop - 0.01:
		c = _escurece(c, 0.8)
	return Color(c.r, c.g, c.b)

## janela de fora com acabamento: peitoril, verga ou guarnição (por estilo), travessas, grade, venezianas de lâminas
func _guarnicao_janela(ax: int, pc: float, o0: float, o1: float, yb: float, yt: float, esp: float, fora: int, tipo: String, v: Dictionary) -> void:
	var s := float(fora)
	var fz := esp * 0.5
	var sk := _bit_dentro(ax, s)
	var st := String(vari.jan)
	if tipo == "vitrine":
		bx(_w6("concreto"), _pp(ax, pc, o0 - 0.05, yb - 0.06, s * (fz - 0.02)), _pp(ax, pc, o1 + 0.05, yb, s * (fz + 0.06)), false, c_verga, {"skip": sk})
		return
	# peitoril (pingadeira saindo da parede)
	var pm := m_verga
	var pcor := c_verga
	var pe := 0.07
	var po := 0.075
	if st == "madeira" and rdeco.randf() < 0.5:
		pm = "adobe"
		pcor = _escurece(c_ext, 0.94)
		pe = 0.04
		po = 0.05
	bx(_w6(pm), _pp(ax, pc, o0 - pe, yb - 0.065, s * (fz - 0.03)), _pp(ax, pc, o1 + pe, yb, s * (fz + po)), false, pcor, {"skip": sk})
	match st:
		"madeira":
			bx(_w6("madeira_escura"), _pp(ax, pc, o0 - 0.2, yt, s * (fz - 0.06)), _pp(ax, pc, o1 + 0.2, yt + 0.17, s * (fz + 0.035)), false, Color.WHITE, {"skip": sk})
		"larga", "tabua":
			var bw := 0.1
			var mg := "pintura" if st == "larga" else "madeira"
			bx(_w6(mg), _pp(ax, pc, o0 - bw, yb, s * (fz - 0.01)), _pp(ax, pc, o0, yt + bw, s * (fz + 0.02)), false, c_guarn, {"skip": sk})
			bx(_w6(mg), _pp(ax, pc, o1, yb, s * (fz - 0.01)), _pp(ax, pc, o1 + bw, yt + bw, s * (fz + 0.02)), false, c_guarn, {"skip": sk})
			bx(_w6(mg), _pp(ax, pc, o0, yt, s * (fz - 0.01)), _pp(ax, pc, o1, yt + bw, s * (fz + 0.02)), false, c_guarn, {"skip": sk})
		"verga":
			bx(_w6("pintura"), _pp(ax, pc, o0 - 0.1, yt, s * (fz - 0.01)), _pp(ax, pc, o1 + 0.1, yt + 0.14, s * (fz + 0.02)), false, c_guarn, {"skip": sk})
		"concreto":
			bx(_w6("concreto"), _pp(ax, pc, o0 - 0.12, yt, s * (fz - 0.01)), _pp(ax, pc, o1 + 0.12, yt + 0.2, s * (fz + 0.012)), false, c_verga, {"skip": sk})
		"brise":
			bx(_w6("concreto"), _pp(ax, pc, o0 - 0.15, yt + 0.06, s * (fz - 0.01)), _pp(ax, pc, o1 + 0.15, yt + 0.16, s * (fz + 0.42)), false, c_verga, {"skip": sk})
	# sem travessas nem grade: todas as janelas do deserto são de vidro inteiro e deixam pular (como na ilha)
	# venezianas abertas na parede (lâminas pintadas)
	if tipo == "janela" and bool(jan.ven) and v.get("ven", true):
		var lw := (o1 - o0) * 0.5
		for lado in [-1.0, 1.0]:
			var a0v := o0 - lw if lado < 0.0 else o1
			bx(_w6("veneziana"), _pp(ax, pc, a0v, yb, s * (fz + 0.006)), _pp(ax, pc, a0v + lw, yt, s * (fz + 0.042)), false, c_jan, {"skip": sk, "uvr": Rect2(0, 0, 1, 1)})

## porta de fora com acabamento: verga ou guarnição; na porta da frente sem varanda, uma marquise
func _guarnicao_porta(ax: int, pc: float, o0: float, o1: float, yb: float, yt: float, esp: float, fora: int) -> void:
	var s := float(fora)
	var fz := esp * 0.5
	var sk := _bit_dentro(ax, s)
	var st := String(vari.jan)
	match st:
		"madeira":
			bx(_w6("madeira_escura"), _pp(ax, pc, o0 - 0.26, yt, s * (fz - 0.06)), _pp(ax, pc, o1 + 0.26, yt + 0.2, s * (fz + 0.04)), false, Color.WHITE, {"skip": sk})
		"larga", "tabua":
			var bw := 0.13
			var mg := "pintura" if st == "larga" else "madeira"
			bx(_w6(mg), _pp(ax, pc, o0 - bw, yb, s * (fz - 0.01)), _pp(ax, pc, o0, yt + bw, s * (fz + 0.02)), false, c_guarn, {"skip": sk})
			bx(_w6(mg), _pp(ax, pc, o1, yb, s * (fz - 0.01)), _pp(ax, pc, o1 + bw, yt + bw, s * (fz + 0.02)), false, c_guarn, {"skip": sk})
			bx(_w6(mg), _pp(ax, pc, o0, yt, s * (fz - 0.01)), _pp(ax, pc, o1, yt + bw, s * (fz + 0.02)), false, c_guarn, {"skip": sk})
		"verga":
			bx(_w6("pintura"), _pp(ax, pc, o0 - 0.12, yt, s * (fz - 0.01)), _pp(ax, pc, o1 + 0.12, yt + 0.16, s * (fz + 0.025)), false, c_guarn, {"skip": sk})
		"concreto", "brise":
			bx(_w6("concreto"), _pp(ax, pc, o0 - 0.15, yt, s * (fz - 0.01)), _pp(ax, pc, o1 + 0.15, yt + 0.22, s * (fz + 0.015)), false, c_verga, {"skip": sk})
	if ax == 0 and fora > 0 and yb < 0.1 and float(b.get("varanda", 0.0)) <= 0.5:
		match int(vari.marquise):
			1:
				# laje fininha de concreto em cima da porta
				bx(_w6("concreto"), _pp(ax, pc, o0 - 0.4, yt + 0.3, s * fz), _pp(ax, pc, o1 + 0.4, yt + 0.42, s * (fz + 0.85)), false, Color(0.9, 0.88, 0.84), {"skip": sk})
			2:
				# portal de madeira: duas vigas redondas e tábuas por cima
				for xa in [o0 - 0.2, o1 + 0.2]:
					K.tubo("madeira_escura", P(_pp(ax, pc, xa, yt + 0.3, s * (fz - 0.05))), P(_pp(ax, pc, xa, yt + 0.3, s * (fz + 0.95))), 0.07, 6)
				bx(_w6("madeira"), _pp(ax, pc, o0 - 0.35, yt + 0.37, s * fz), _pp(ax, pc, o1 + 0.35, yt + 0.42, s * (fz + 0.85)), false, Color(0.8, 0.74, 0.66), {"skip": sk})

## guarda-corpo inclinado de p0 a p1 (locais, na altura dos degraus): postes e duas barras em viga
func _guarda_rampa(p0: Vector3, p1: Vector3, h: float, m: String, c: Color) -> void:
	var dv := p1 - p0
	var L := Vector2(dv.x, dv.z).length()
	if L < 0.1:
		return
	var nps := maxi(1, int(ceil(L / 1.3)))
	for i in nps + 1:
		var q := p0 + dv * (float(i) / nps)
		bx(_w6(m), q + Vector3(-0.025, 0, -0.025), q + Vector3(0.025, h, 0.025), false, c)
	K.viga(m, P(p0 + Vector3(0, h, 0)), P(p1 + Vector3(0, h, 0)), 0.06, 0.05, c)
	K.viga(m, P(p0 + Vector3(0, h * 0.5, 0)), P(p1 + Vector3(0, h * 0.5, 0)), 0.03, 0.03, c)

## acabamento de dentro: rodapé nas paredes (fora das portas e da escada), barra pintada (algumas casas) e vigas no
## forro do adobe
func _acabamento_int() -> void:
	K.alvo = "inte"
	var lanes: int = _plan.lanes
	var xs: float = _plan.xs
	var xe: float = _plan.xe
	var rod_m := "madeira_escura"
	var rod_c := Color.WHITE
	match piso:
		"ceramica":
			rod_m = "ceramica"
		"ladrilho":
			rod_m = "pintura"
			rod_c = Color(0.3, 0.3, 0.3)
		"concreto":
			rod_m = "concreto"
			rod_c = Color(0.75, 0.74, 0.72)
	var hbar := minf(1.1, float(jan.p) - 0.06)
	var barra := bool(vari.barra) and c_barra.r >= 0.0
	for reg in paredes_reg:
		if bool(reg.para):
			continue
		var fora: int = reg.fora
		var ax: int = reg.ax
		var pc: float = reg.pc
		var esp: float = reg.esp
		var y0: float = reg.y0
		var a0: float = reg.a0
		var a1: float = reg.a1
		if fora != 0 and ax == 0:
			a0 = maxf(a0, -hw + EP)
			a1 = minf(a1, hw - EP)
		var tira := []
		var tira_b := []
		for v in reg.vaos:
			var c0 := float(v.c) - float(v.w) * 0.5
			var c1 := float(v.c) + float(v.w) * 0.5
			if float(v.b) < 0.12:
				tira.append(Vector2(c0 - 0.01, c1 + 0.01))
			if float(v.b) < hbar + 0.05:
				tira_b.append(Vector2(c0 - 0.01, c1 + 0.01))
		if lanes > 0 and ax == 0 and fora < 0:
			tira.append(Vector2(xs - 0.15, xe + 0.15))
			tira_b.append(Vector2(xs - 0.15, xe + 0.15))
		var lados: Array = [-1.0, 1.0] if fora == 0 else [-float(fora)]
		for sg in lados:
			var g: float = sg
			var face := g * esp * 0.5
			for l in _livres(a0, a1, tira):
				var lv: Vector2 = l
				var sk := 32 | (3 if ax == 0 else 12) | _bit_dentro(ax, g)
				bx(_w6(rod_m), _pp(ax, pc, lv.x, y0, face), _pp(ax, pc, lv.y, y0 + 0.085, face + g * 0.014), false, rod_c, {"skip": sk})
			if barra:
				for l in _livres(a0, a1, tira_b):
					var lv: Vector2 = l
					_faixa_parede(inn, ax, pc, face + g * 0.002, lv.x, lv.y, y0 + 0.06, y0 + hbar, c_barra, c_barra)
					_faixa_parede(inn, ax, pc, face + g * 0.002, lv.x, lv.y, y0 + hbar, y0 + hbar + 0.03, _escurece(c_barra, 0.7), _escurece(c_barra, 0.7))
	# vigas no forro (adobe), as mesmas que saem na fachada
	if bool(vari.vigas):
		var lA: Rect2 = _plan.lA
		var lB: Rect2 = _plan.lB
		var terraco: bool = _plan.terraco
		for f in n:
			var yc := f * AND + AND - LAJE
			var buraco := Rect2()
			if lanes > 0 and (f < n - 1 or terraco):
				buraco = lB if (f % 2) == 1 else lA
			for xv in vari.vx:
				var x: float = xv
				if bool(_plan.tem_xp) and absf(x - float(_plan.xp)) < 0.25:
					continue
				var trechos: Array = [Vector2(-hd + EP, hd - EP)]
				if buraco.size.x > 0.0 and x > buraco.position.x - 0.12 and x < buraco.end.x + 0.12:
					trechos = _livres(-hd + EP, hd - EP, [Vector2(buraco.position.y - 0.05, buraco.end.y + 0.05)])
				for tr in trechos:
					var tv: Vector2 = tr
					bx(_w6("madeira_escura"), Vector3(x - 0.08, yc - 0.17, tv.x), Vector3(x + 0.08, yc, tv.y), false, Color.WHITE, {"skip": 16 | 4 | 8})
	K.alvo = "pred"

## telhado de duas águas com acabamento: testeiras nos oitões e veneziana de ventilação nos oitões
func _acabamento_duas(topo: float, m: String, ov: float, yr: float, ye: float) -> void:
	var mb := "madeira_escura"
	var cb := Color.WHITE
	if String(b.est) == "madeira":
		mb = "pintura"
		cb = c_mold
	for s in [-1.0, 1.0]:
		var xo: float = s * (hw + ov + 0.025)
		for sz in [-1.0, 1.0]:
			var zz: float = sz * (hd + ov + 0.03)
			K.viga(mb, P(Vector3(xo, ye - 0.06, zz)), P(Vector3(xo, yr - 0.04, 0.0)), 0.05, 0.22, cb)
		# veneziana de ventilação do sótão no oitão
		var yv := topo + (yr - topo) * 0.42
		var mats := _w6("pintura")
		mats[0 if s > 0.0 else 1] = "ripas"
		bx(mats, Vector3(s * (hw - 0.02), yv - 0.22, -0.32), Vector3(s * (hw + 0.04), yv + 0.22, 0.32), false, c_jan if bool(jan.ven) else c_guarn)

# ================================================================ móveis e loot
func _loot(p: Vector3) -> void:
	K.ponto_loot(P(p + Vector3(0, 0.05, 0)))
	conta.loot += 1

func _livre(f: int, r: Rect2) -> bool:
	for o in ocup:
		if int(o[0]) == f and (o[1] as Rect2).intersects(r):
			return false
	return true

## longe da frente das janelas (por dentro): o jogador pula a janela e cai no chão livre
func _longe_jan(f: int, r: Rect2) -> bool:
	for o in jan_ocup:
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
		"casa":
			# quarto (cama com criado-mudo) ou sala (sofá), mesa com cadeiras e guarda-roupa
			if rng.randf() < 0.6:
				var cw := 1.4 if rng.randf() < 0.5 else 1.0
				L.append(["cama", cw + 0.5, 2.0, 0.55, {"cri": 0.5}])
				if rng.randf() < 0.3:
					L.append(["sofa", 1.9, 0.85, 0.8])
			else:
				L.append(["sofa", 1.9, 0.85, 0.8])
			if rng.randf() < 0.6:
				L.append(["mesa", 1.4, 0.8, 0.76])
			if rng.randf() < 0.6:
				L.append(["armario", 1.1, 0.55, 1.9])
		"fundo_casa":
			# cozinha: balcão com pia, geladeira, fogão e mesa
			L.append(["balcao", minf(2.4, r.size.x * 0.4), 0.6, 0.92, {"coz": true}])
			if rng.randf() < 0.75:
				L.append(["geladeira", 0.72, 0.7, 1.75])
			if rng.randf() < 0.65:
				L.append(["fogao", 0.6, 0.6, 0.85])
			if rng.randf() < 0.7:
				L.append(["mesa", 1.4, 0.8, 0.76])
			if rng.randf() < 0.3:
				L.append(["armario", 1.1, 0.55, 1.9])
		"loja", "fundo_loja", "lanchonete", "fundo_lanchonete":
			var ng := clampi(int(area / 14.0), 1, 4)
			for i in ng:
				L.append(["gondola", 2.2, 0.7, 1.5])
			L.append(["balcao", 2.6, 0.7, 1.0, {"caixa": true}])
			if uso.ends_with("lanchonete"):
				L.append(["mesa", 1.2, 0.8, 0.76])
				L.append(["mesa", 1.2, 0.8, 0.76])
		"escritorio", "fundo_escritorio", "estacao", "fundo_estacao":
			L.append(["mesa", 1.6, 0.8, 0.76, {"cad": 1, "pc": true}])
			if rng.randf() < 0.7:
				L.append(["mesa", 1.6, 0.8, 0.76, {"cad": 1, "pc": true}])
			L.append(["arquivo", 0.6, 0.6, 1.4])
			if rng.randf() < 0.5:
				L.append(["armario", 1.1, 0.55, 1.9])
		"hotel", "fundo_hotel":
			L.append(["cama", 1.9, 2.0, 0.55, {"cri": 0.5}])
			if area > 14.0:
				L.append(["cama", 1.5, 2.0, 0.55, {"cri": 0.5}])
			L.append(["armario", 1.1, 0.55, 1.9])
		"banco", "fundo_banco":
			if uso == "fundo_banco":
				L.append(["cofre", 1.6, 1.0, 2.0])
			else:
				L.append(["balcao", minf(5.0, r.size.x - 1.0), 0.7, 1.1])
				L.append(["mesa", 1.4, 0.8, 0.76, {"cad": 1, "pc": true}])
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

## põe um móvel encostado numa parede do cômodo (tenta lugares até caber): fora da passagem das portas, longe da
## frente das janelas (dá para pular por dentro) e dos outros móveis; a mesa conta as cadeiras em volta dela
func _poe(f: int, r: Rect2, y: float, it: Array) -> void:
	var tp: String = it[0]
	var lw: float = it[1]
	var fd: float = it[2]
	var h: float = it[3]
	var ex: Dictionary = it[4] if it.size() > 4 else {}
	var cad := MOV_CAD if tp == "mesa" else 0.0
	for tent in 30:
		var lado := rng.randi() % 4
		var meio := (tp == "mesa" or tp == "caixas" or tp == "barril") and rng.randf() < 0.5
		# retângulo total (móvel + cadeiras): tw em x, td em z
		var fundo := fd + cad * (2.0 if meio else 1.0)
		var tw := lw if lado < 2 else fundo
		var td := fundo if lado < 2 else lw
		var cx := 0.0
		var cz := 0.0
		if meio:
			if r.size.x < tw + 1.3 or r.size.y < td + 1.3:
				continue
			cx = rng.randf_range(r.position.x + tw * 0.5 + 0.6, r.end.x - tw * 0.5 - 0.6)
			cz = rng.randf_range(r.position.y + td * 0.5 + 0.6, r.end.y - td * 0.5 - 0.6)
		else:
			match lado:
				0:
					cx = rng.randf_range(r.position.x + tw * 0.5 + 0.05, r.end.x - tw * 0.5 - 0.05)
					cz = r.position.y + td * 0.5 + 0.05
				1:
					cx = rng.randf_range(r.position.x + tw * 0.5 + 0.05, r.end.x - tw * 0.5 - 0.05)
					cz = r.end.y - td * 0.5 - 0.05
				2:
					cx = r.position.x + tw * 0.5 + 0.05
					cz = rng.randf_range(r.position.y + td * 0.5 + 0.05, r.end.y - td * 0.5 - 0.05)
				3:
					cx = r.end.x - tw * 0.5 - 0.05
					cz = rng.randf_range(r.position.y + td * 0.5 + 0.05, r.end.y - td * 0.5 - 0.05)
		var rr := Rect2(cx - tw * 0.5, cz - td * 0.5, tw, td)
		if rr.position.x < r.position.x - 0.01 or rr.end.x > r.end.x + 0.01 or rr.position.y < r.position.y - 0.01 or rr.end.y > r.end.y + 0.01:
			continue
		if not _livre(f, rr.grow(0.15)) or not _longe_jan(f, rr):
			continue
		ocup.append([f, rr.grow(0.25)])
		# o móvel em si (sem a faixa das cadeiras): encostado na parede, cadeiras do lado de dentro
		var mc := Vector3(cx, y, cz)
		var ms := Vector2(lw, fd) if lado < 2 else Vector2(fd, lw)
		var ml := lado
		if meio:
			ml = 4 if lado < 2 else 5
		elif cad > 0.0:
			match lado:
				0:
					mc.z -= cad * 0.5
				1:
					mc.z += cad * 0.5
				2:
					mc.x -= cad * 0.5
				3:
					mc.x += cad * 0.5
		_movel(tp, mc, ms, h, ml, ex)
		return

# ---------------------------------------------------------------- móveis
## faixa das cadeiras em volta da mesa (m)
const MOV_CAD := 0.55
## madeira dos móveis (multiplica a textura)
const MOV_MAD := [Color(1.0, 0.96, 0.9), Color(0.82, 0.7, 0.58), Color(0.66, 0.5, 0.38), Color(1.05, 0.9, 0.72), Color(0.92, 0.86, 0.8)]
## cobertores
const MOV_COB := [Color(0.62, 0.2, 0.22), Color(0.22, 0.32, 0.55), Color(0.42, 0.5, 0.3), Color(0.86, 0.64, 0.26), Color(0.2, 0.5, 0.5),
	Color(0.84, 0.76, 0.64), Color(0.55, 0.36, 0.56)]
## tecidos do sofá
const MOV_SOFA := [Color(0.52, 0.33, 0.24), Color(0.34, 0.48, 0.36), Color(0.4, 0.47, 0.57), Color(0.78, 0.6, 0.3), Color(0.58, 0.24, 0.26),
	Color(0.8, 0.73, 0.62), Color(0.3, 0.3, 0.33)]

var rmov := RandomNumberGenerator.new()   # cores e enfeites dos móveis (não mexe no rng do prédio)
var _mo := Vector3.ZERO                   # referencial do móvel: meio da beirada encostada na parede, no chão
var _mu := Vector3(1, 0, 0)               # ao longo da parede
var _mv := Vector3(0, 0, 1)               # saindo da parede (para dentro do cômodo)

## monta o referencial do móvel e devolve (largura ao longo da parede, fundo)
## lado: 0..3 encostado na parede z-, z+, x-, x+; 4 = no meio (comprido em x), 5 = no meio (comprido em z)
func _mref(c: Vector3, s: Vector2, lado: int) -> Vector2:
	match lado:
		1:
			_mo = Vector3(c.x, c.y, c.z + s.y * 0.5)
			_mu = Vector3(-1, 0, 0)
			_mv = Vector3(0, 0, -1)
			return Vector2(s.x, s.y)
		2, 5:
			_mo = Vector3(c.x - s.x * 0.5, c.y, c.z)
			_mu = Vector3(0, 0, -1)
			_mv = Vector3(1, 0, 0)
			return Vector2(s.y, s.x)
		3:
			_mo = Vector3(c.x + s.x * 0.5, c.y, c.z)
			_mu = Vector3(0, 0, 1)
			_mv = Vector3(-1, 0, 0)
			return Vector2(s.y, s.x)
	_mo = Vector3(c.x, c.y, c.z - s.y * 0.5)
	_mu = Vector3(1, 0, 0)
	_mv = Vector3(0, 0, 1)
	return Vector2(s.x, s.y)

## ponto do móvel: u ao longo da parede, y para cima, v saindo da parede
func _mp(u: float, y: float, v: float) -> Vector3:
	return _mo + _mu * u + Vector3(0, y, 0) + _mv * v

## caixa do móvel com os cantos no referencial (x = u, y, z = v); skip = faces que não aparecem (32 = a de baixo)
func _mb(m: String, a: Vector3, z: Vector3, cor := Color.WHITE, skip := 0) -> void:
	var p := _mp(a.x, a.y, a.z)
	var q := _mp(z.x, z.y, z.z)
	if skip != 0:
		bx(_w6(m), p, q, false, cor, {"skip": skip})
	else:
		bx(_w6(m), p, q, false, cor)

## caixa macia do móvel (quinas chanfradas; a face de baixo só com fundo = true)
func _mbs(m: String, a: Vector3, z: Vector3, bev: float, cor := Color.WHITE, fundo := false) -> void:
	_cxb(m, _mp(a.x, a.y, a.z), _mp(z.x, z.y, z.z), bev, cor, fundo)

## colisão no referencial do móvel
func _mcol(a: Vector3, z: Vector3) -> void:
	_col(_mp(a.x, a.y, a.z), _mp(z.x, z.y, z.z))

## caixa macia: quinas de cima e em pé chanfradas, normais suaves (30 triângulos; +6 com a face de baixo)
func _cxb(m: String, a: Vector3, z: Vector3, bev: float, cor := Color.WHITE, fundo := false) -> void:
	var lo := Vector3(minf(a.x, z.x), minf(a.y, z.y), minf(a.z, z.z))
	var hi := Vector3(maxf(a.x, z.x), maxf(a.y, z.y), maxf(a.z, z.z))
	var s := hi - lo
	var e := minf(bev, minf(s.x, minf(s.y, s.z)) * 0.45)
	if e < 0.004:
		if fundo:
			bx(_w6(m), lo, hi, false, cor)
		else:
			bx(_w6(m), lo, hi, false, cor, {"skip": 32})
		return
	var x0 := lo.x
	var x1 := hi.x
	var y0 := lo.y
	var y1 := hi.y
	var z0 := lo.z
	var z1 := hi.z
	var ye := y1 - e
	var X := Vector3(1, 0, 0)
	var Y := Vector3(0, 1, 0)
	var Z := Vector3(0, 0, 1)
	# laterais e topo
	_qs(m, [Vector3(x1, y0, z0 + e), Vector3(x1, y0, z1 - e), Vector3(x1, ye, z1 - e), Vector3(x1, ye, z0 + e)], [X, X, X, X], cor)
	_qs(m, [Vector3(x0, y0, z0 + e), Vector3(x0, y0, z1 - e), Vector3(x0, ye, z1 - e), Vector3(x0, ye, z0 + e)], [-X, -X, -X, -X], cor)
	_qs(m, [Vector3(x0 + e, y0, z1), Vector3(x1 - e, y0, z1), Vector3(x1 - e, ye, z1), Vector3(x0 + e, ye, z1)], [Z, Z, Z, Z], cor)
	_qs(m, [Vector3(x0 + e, y0, z0), Vector3(x1 - e, y0, z0), Vector3(x1 - e, ye, z0), Vector3(x0 + e, ye, z0)], [-Z, -Z, -Z, -Z], cor)
	_qs(m, [Vector3(x0 + e, y1, z0 + e), Vector3(x1 - e, y1, z0 + e), Vector3(x1 - e, y1, z1 - e), Vector3(x0 + e, y1, z1 - e)], [Y, Y, Y, Y], cor)
	# chanfros de cima
	_qs(m, [Vector3(x1 - e, y1, z0 + e), Vector3(x1 - e, y1, z1 - e), Vector3(x1, ye, z1 - e), Vector3(x1, ye, z0 + e)], [Y, Y, X, X], cor)
	_qs(m, [Vector3(x0 + e, y1, z0 + e), Vector3(x0 + e, y1, z1 - e), Vector3(x0, ye, z1 - e), Vector3(x0, ye, z0 + e)], [Y, Y, -X, -X], cor)
	_qs(m, [Vector3(x0 + e, y1, z1 - e), Vector3(x1 - e, y1, z1 - e), Vector3(x1 - e, ye, z1), Vector3(x0 + e, ye, z1)], [Y, Y, Z, Z], cor)
	_qs(m, [Vector3(x0 + e, y1, z0 + e), Vector3(x1 - e, y1, z0 + e), Vector3(x1 - e, ye, z0), Vector3(x0 + e, ye, z0)], [Y, Y, -Z, -Z], cor)
	# quinas em pé e cantos de cima
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var xf := x1 if sx > 0.0 else x0
			var zf := z1 if sz > 0.0 else z0
			var xi := xf - sx * e
			var zi := zf - sz * e
			var NX := X * sx
			var NZ := Z * sz
			_qs(m, [Vector3(xf, y0, zi), Vector3(xf, ye, zi), Vector3(xi, ye, zf), Vector3(xi, y0, zf)], [NX, NX, NZ, NZ], cor)
			_qs(m, [Vector3(xi, y1, zi), Vector3(xf, ye, zi), Vector3(xi, ye, zf)], [Y, NX, NZ], cor)
	if fundo:
		_qs(m, [Vector3(x0 + e, y0, z0), Vector3(x1 - e, y0, z0), Vector3(x1 - e, y0, z1), Vector3(x0 + e, y0, z1)], [-Y, -Y, -Y, -Y], cor)
		_qs(m, [Vector3(x0, y0, z0 + e), Vector3(x0 + e, y0, z0 + e), Vector3(x0 + e, y0, z1 - e), Vector3(x0, y0, z1 - e)], [-Y, -Y, -Y, -Y], cor)
		_qs(m, [Vector3(x1 - e, y0, z0 + e), Vector3(x1, y0, z0 + e), Vector3(x1, y0, z1 - e), Vector3(x1 - e, y0, z1 - e)], [-Y, -Y, -Y, -Y], cor)

## quadrilátero (ou triângulo) local com uma normal em cada canto, UV pelo mundo
func _qs(m: String, pts: Array, nrm: Array, cor: Color) -> void:
	var W := []
	var N := []
	var U := []
	var na := Vector3.ZERO
	for q in nrm:
		na += q as Vector3
	var nw := (T.basis * na).normalized()
	for i in pts.size():
		var p: Vector3 = T * (pts[i] as Vector3)
		W.append(p)
		N.append((T.basis * (nrm[i] as Vector3)).normalized())
		U.append(K.uvw(m, p, nw))
	if pts.size() == 4:
		K.quad_n(m, W, N, U, cor)
	else:
		K.tri_n(m, W, N, U, cor)

func _movel(tp: String, c: Vector3, s: Vector2, h: float, lado: int, ex := {}) -> void:
	rmov.seed = int(b.seed) * 31 + int(round(c.x * 10.0)) * 7349 + int(round(c.z * 10.0)) * 1931 + int(round(c.y * 10.0)) * 17
	var WD := _mref(c, s, lado)
	var W := WD.x
	var D := WD.y
	match tp:
		"mesa":
			_m_mesa(W, D, h, lado, ex)
		"cama":
			_m_cama(W, D, ex)
		"beliche":
			_m_beliche(W, D, h)
		"armario":
			_m_armario(W, D, h)
		"arquivo":
			_m_arquivo(W, D, h)
		"cofre":
			_m_cofre(W, D, h)
		"sofa":
			_m_sofa(W, D, h)
		"balcao":
			_m_balcao(W, D, h, ex)
		"gondola":
			_m_gondola(W, D, h)
		"geladeira":
			_m_geladeira(W, D, h)
		"fogao":
			_m_fogao(W, D, h)
		"caixas":
			# caixotes de madeira empilhados (textura de caixote), um pouco tortos
			var tam := minf(s.x, s.y)
			var yb := 0.0
			for k in 1 + rmov.randi() % 2:
				var sz := tam * (1.0 if k == 0 else rmov.randf_range(0.7, 0.85))
				var hh := minf(sz * rmov.randf_range(0.8, 1.0), 1.0)
				_gcaixote(Vector3(c.x + rmov.randf_range(-0.05, 0.05), c.y + yb, c.z + rmov.randf_range(-0.05, 0.05)), rmov.randf_range(-0.2, 0.2), Vector3(sz, hh, sz), rmov.randi() % 6)
				yb += hh
		"barril":
			var cb: Color = [Color(0.8, 0.5, 0.35), Color(0.55, 0.6, 0.62), Color(0.7, 0.42, 0.3)][rmov.randi() % 3]
			K.cilindro("ferrugem", P(c), 0.32, 0.95, 10, cb)
			for yy: float in [0.3, 0.64]:
				K.cilindro("ferrugem", P(c + Vector3(0, yy, 0)), 0.335, 0.035, 10, cb.darkened(0.25), false)
			_col(c + Vector3(-0.3, 0, -0.3), c + Vector3(0.3, 0.95, 0.3))

## mesa com tampo, saia e pés; cadeiras com encosto do lado de dentro (ou dos dois lados, no meio do cômodo)
func _m_mesa(W: float, D: float, h: float, lado: int, ex: Dictionary) -> void:
	var hw := W * 0.5
	var mad: Color = MOV_MAD[rmov.randi() % MOV_MAD.size()]
	var e := 0.05
	_mb("piso_madeira", Vector3(-hw, h - 0.04, 0.0), Vector3(hw, h, D), mad.lightened(0.1))
	# saia embaixo do tampo
	_mb("madeira", Vector3(-hw + e, h - 0.13, e), Vector3(hw - e, h - 0.04, e + 0.025), mad, 48)
	_mb("madeira", Vector3(-hw + e, h - 0.13, D - e - 0.025), Vector3(hw - e, h - 0.04, D - e), mad, 48)
	_mb("madeira", Vector3(-hw + e, h - 0.13, e + 0.025), Vector3(-hw + e + 0.025, h - 0.04, D - e - 0.025), mad, 48)
	_mb("madeira", Vector3(hw - e - 0.025, h - 0.13, e + 0.025), Vector3(hw - e, h - 0.04, D - e - 0.025), mad, 48)
	# pés
	for su: float in [-1.0, 1.0]:
		for pv: float in [e + 0.03, D - e - 0.03]:
			var pu := su * (hw - e - 0.03)
			_mb("madeira", Vector3(pu - 0.03, 0.0, pv - 0.03), Vector3(pu + 0.03, h - 0.04, pv + 0.03), mad.darkened(0.12), 48)
	_mcol(Vector3(-hw, 0.0, 0.0), Vector3(hw, h, D))
	# cadeiras
	var nc: int = int(ex.get("cad", 2 if W >= 1.3 else 1))
	var cc: Color = mad if rmov.randf() < 0.6 else MOV_MAD[rmov.randi() % MOV_MAD.size()]
	for sl: float in ([1.0] if lado < 4 else [1.0, -1.0]):
		for i in nc:
			var cu := 0.0 if nc == 1 else (W * 0.25 if i == 0 else -W * 0.25)
			var sai := rmov.randf_range(0.0, 0.1)
			if sl > 0.0:
				_cadeira(cu + rmov.randf_range(-0.04, 0.04), D - 0.06 + sai, 1.0, cc)
			else:
				_cadeira(cu + rmov.randf_range(-0.04, 0.04), 0.06 - sai, -1.0, cc)
	# em cima: computador (escritório) ou uma fruteira
	if ex.get("pc", false):
		var mu := rmov.randf_range(-hw * 0.3, hw * 0.3)
		var pr := Color(0.16, 0.16, 0.18)
		_mb("plastico", Vector3(mu - 0.12, h, 0.12), Vector3(mu + 0.12, h + 0.015, 0.3), pr, 32)
		_mb("plastico", Vector3(mu - 0.025, h + 0.015, 0.16), Vector3(mu + 0.025, h + 0.2, 0.19), pr, 32)
		var tv := Color(0.16, 0.2, 0.26)
		var cols := [pr, pr, pr, pr, pr, pr]
		cols[_face_de(_mv)] = tv
		var p := _mp(mu - 0.27, h + 0.12, 0.19)
		var q := _mp(mu + 0.27, h + 0.45, 0.23)
		bx(_w6("plastico"), p, q, false, Color.WHITE, {"cols": cols})
		_mb("plastico", Vector3(mu - 0.22, h, 0.36), Vector3(mu + 0.22, h + 0.02, 0.5), Color(0.2, 0.2, 0.22), 32)
	elif rmov.randf() < 0.45:
		var fp := _mp(rmov.randf_range(-hw * 0.4, hw * 0.4), h, D * 0.5)
		K.cilindro("plastico", P(fp), 0.1, 0.06, 8, Color(0.9, 0.88, 0.82), false, 0.14)
		for k in 3:
			var ang := TAU * k / 3.0 + rmov.randf()
			var fc: Color = [Color(0.85, 0.2, 0.12), Color(0.95, 0.75, 0.15), Color(0.4, 0.7, 0.2)][k]
			bx(_w6("plastico"), fp + Vector3(cos(ang) * 0.05 - 0.03, 0.04, sin(ang) * 0.05 - 0.03), fp + Vector3(cos(ang) * 0.05 + 0.03, 0.1, sin(ang) * 0.05 + 0.03), false, fc)

## índice da face da caixa (ordem do kit: +x, -x, +z, -z, +y, -y) que olha para a direção local d
func _face_de(d: Vector3) -> int:
	if absf(d.x) > 0.5:
		return 0 if d.x > 0.0 else 1
	if absf(d.z) > 0.5:
		return 2 if d.z > 0.0 else 3
	return 4 if d.y > 0.0 else 5

## cadeira de madeira: assento, pés e encosto com duas réguas; v0 = beirada da mesa, sg = para que lado sai
func _cadeira(u: float, v0: float, sg: float, cor: Color) -> void:
	var a := v0 + sg * 0.02
	var z := v0 + sg * 0.44
	var hs := 0.46
	var t := 0.035
	var pe := cor.darkened(0.15)
	_mb("madeira", Vector3(u - 0.21, hs - 0.045, minf(a, z)), Vector3(u + 0.21, hs, maxf(a, z)), cor)
	for su: float in [-1.0, 1.0]:
		var pu := u + su * (0.21 - t * 0.5 - 0.012)
		var vf := a + sg * (t * 0.5 + 0.012)
		_mb("madeira", Vector3(pu - t * 0.5, 0.0, vf - t * 0.5), Vector3(pu + t * 0.5, hs - 0.045, vf + t * 0.5), pe, 48)
		var vt := z - sg * (t * 0.5 + 0.012)
		_mb("madeira", Vector3(pu - t * 0.5, 0.0, vt - t * 0.5), Vector3(pu + t * 0.5, 0.94, vt + t * 0.5), pe, 32)
	var vr := z - sg * (t * 0.5 + 0.012)
	_mb("madeira", Vector3(u - 0.19, 0.62, vr - 0.012), Vector3(u + 0.19, 0.69, vr + 0.012), cor)
	_mb("madeira", Vector3(u - 0.19, 0.8, vr - 0.012), Vector3(u + 0.19, 0.91, vr + 0.012), cor)

## cama: cabeceira com postes, pés, laterais, colchão, cobertor com o lençol dobrado, travesseiros e criado-mudo
func _m_cama(W: float, D: float, ex: Dictionary) -> void:
	var cri: float = float(ex.get("cri", 0.0))
	var lc := -1.0 if rmov.randf() < 0.5 else 1.0
	var bw := W - cri
	var u0 := -W * 0.5 + (cri if lc < 0.0 else 0.0)
	var u1 := u0 + bw
	var mad: Color = MOV_MAD[rmov.randi() % MOV_MAD.size()]
	var cob: Color = MOV_COB[rmov.randi() % MOV_COB.size()]
	var bco := Color(0.95, 0.94, 0.9)
	var pe := mad.darkened(0.1)
	# cabeceira: dois postes, painel e travessa
	_mb("madeira", Vector3(u0, 0.0, 0.0), Vector3(u0 + 0.06, 1.0, 0.06), pe, 32)
	_mb("madeira", Vector3(u1 - 0.06, 0.0, 0.0), Vector3(u1, 1.0, 0.06), pe, 32)
	_mb("madeira", Vector3(u0 + 0.06, 0.3, 0.01), Vector3(u1 - 0.06, 0.9, 0.05), mad, 0)
	_mbs("madeira", Vector3(u0 - 0.01, 0.9, -0.005), Vector3(u1 + 0.01, 0.97, 0.07), 0.015, pe, true)
	# pés da cama e painel dos pés
	_mb("madeira", Vector3(u0, 0.0, D - 0.06), Vector3(u0 + 0.06, 0.56, D), pe, 32)
	_mb("madeira", Vector3(u1 - 0.06, 0.0, D - 0.06), Vector3(u1, 0.56, D), pe, 32)
	_mb("madeira", Vector3(u0 + 0.06, 0.18, D - 0.05), Vector3(u1 - 0.06, 0.5, D - 0.015), mad, 0)
	# laterais
	_mb("madeira", Vector3(u0 + 0.005, 0.18, 0.06), Vector3(u0 + 0.045, 0.34, D - 0.06), pe, 0)
	_mb("madeira", Vector3(u1 - 0.045, 0.18, 0.06), Vector3(u1 - 0.005, 0.34, D - 0.06), pe, 0)
	# colchão, cobertor (cai um pouco pelos lados) e lençol dobrado por cima
	_mbs("tecido", Vector3(u0 + 0.05, 0.3, 0.06), Vector3(u1 - 0.05, 0.5, D - 0.06), 0.04, bco, true)
	_mbs("tecido", Vector3(u0 + 0.035, 0.34, 0.66), Vector3(u1 - 0.035, 0.525, D - 0.045), 0.035, cob)
	_mbs("tecido", Vector3(u0 + 0.04, 0.5, 0.6), Vector3(u1 - 0.04, 0.545, 0.78), 0.02, bco.darkened(0.03))
	# travesseiros
	var np := 2 if bw >= 1.3 else 1
	var pw := (bw - 0.22 - 0.06 * (np - 1)) / np
	for i in np:
		var pu := u0 + 0.11 + i * (pw + 0.06)
		_mbs("tecido", Vector3(pu, 0.49, 0.1), Vector3(pu + pw, 0.62, 0.46), 0.055, bco.lightened(0.03))
	_mcol(Vector3(u0, 0.0, 0.0), Vector3(u1, 0.5, D))
	_mcol(Vector3(u0, 0.5, 0.0), Vector3(u1, 0.97, 0.07))
	# criado-mudo com gaveta e abajur
	if cri > 0.3:
		var c0 := -W * 0.5 + 0.03 if lc < 0.0 else u1 + 0.05
		var c1 := c0 + cri - 0.08
		_mb("madeira", Vector3(c0, 0.06, 0.0), Vector3(c1, 0.52, 0.4), mad, 32)
		_mb("madeira_escura", Vector3(c0 + 0.03, 0.0, 0.03), Vector3(c1 - 0.03, 0.06, 0.37), pe.darkened(0.3), 48)
		_mbs("madeira", Vector3(c0 - 0.015, 0.52, -0.005), Vector3(c1 + 0.015, 0.56, 0.42), 0.012, pe, true)
		_mb("madeira", Vector3(c0 + 0.03, 0.3, 0.4), Vector3(c1 - 0.03, 0.48, 0.415), mad.lightened(0.06))
		_mb("metal", Vector3((c0 + c1) * 0.5 - 0.04, 0.38, 0.415), Vector3((c0 + c1) * 0.5 + 0.04, 0.4, 0.43), Color(0.8, 0.72, 0.5))
		var lb := _mp((c0 + c1) * 0.5, 0.56, 0.2)
		K.cilindro("plastico", P(lb), 0.06, 0.03, 8, Color(0.3, 0.28, 0.26))
		K.tubo("metal", P(lb + Vector3(0, 0.03, 0)), P(lb + Vector3(0, 0.24, 0)), 0.01, 5, Color(0.75, 0.7, 0.55), false)
		K.cilindro("tecido", P(lb + Vector3(0, 0.2, 0)), 0.12, 0.15, 10, Color(0.96, 0.9, 0.76), false, 0.075)
		_mcol(Vector3(c0, 0.0, 0.0), Vector3(c1, 0.56, 0.42))

## beliche de ferro: postes, dois estrados com colchão, cobertor verde e travesseiro, escada nos pés
func _m_beliche(W: float, D: float, h: float) -> void:
	var hw := W * 0.5
	var mt := Color(0.34, 0.38, 0.32)
	var t := 0.045
	for su: float in [-1.0, 1.0]:
		var a0 := -hw if su < 0.0 else hw - t
		for vv: float in [0.0, D - t]:
			_mb("metal_escuro", Vector3(a0, 0.0, vv), Vector3(a0 + t, h, vv + t), mt, 32)
	for yb: float in [0.28, 1.2]:
		_mb("metal_escuro", Vector3(-hw, yb, t), Vector3(-hw + 0.03, yb + 0.07, D - t), mt)
		_mb("metal_escuro", Vector3(hw - 0.03, yb, t), Vector3(hw, yb + 0.07, D - t), mt)
		_mb("metal_escuro", Vector3(-hw + t, yb, 0.005), Vector3(hw - t, yb + 0.07, 0.035), mt)
		_mb("metal_escuro", Vector3(-hw + t, yb, D - 0.035), Vector3(hw - t, yb + 0.07, D - 0.005), mt)
		_mbs("tecido", Vector3(-hw + 0.04, yb + 0.05, 0.05), Vector3(hw - 0.04, yb + 0.2, D - 0.05), 0.035, Color(0.88, 0.87, 0.82))
		_mbs("tecido", Vector3(-hw + 0.03, yb + 0.07, 0.62), Vector3(hw - 0.03, yb + 0.215, D - 0.04), 0.03, Color(0.42, 0.47, 0.32))
		_mbs("tecido", Vector3(-hw + 0.13, yb + 0.19, 0.1), Vector3(hw - 0.13, yb + 0.29, 0.42), 0.045, Color(0.93, 0.93, 0.9))
	# grade em cima (não cai da cama) e escada nos pés
	_mb("metal_escuro", Vector3(-hw, 1.5, t), Vector3(-hw + 0.03, 1.54, D * 0.65), mt)
	for yy: float in [0.55, 0.8, 1.02]:
		_mb("metal_escuro", Vector3(-hw + t, yy, D - 0.03), Vector3(hw - t, yy + 0.03, D), mt)
	_mcol(Vector3(-hw, 0.0, 0.0), Vector3(hw, 0.48, D))
	_mcol(Vector3(-hw, 1.2, 0.0), Vector3(hw, 1.42, D))

## guarda-roupa: rodapé recuado, corpo, cornija, gaveta embaixo e duas portas com almofada e puxador
func _m_armario(W: float, D: float, h: float) -> void:
	var hw := W * 0.5
	var mad: Color = MOV_MAD[rmov.randi() % MOV_MAD.size()]
	var pt := mad.lightened(0.05)
	var dd := D - 0.025
	var met := Color(0.78, 0.72, 0.55)
	_mb("madeira_escura", Vector3(-hw + 0.03, 0.0, 0.0), Vector3(hw - 0.03, 0.08, dd - 0.03), mad.darkened(0.3), 48)
	_mb("madeira", Vector3(-hw, 0.08, 0.0), Vector3(hw, h - 0.05, dd), mad, 32)
	_mbs("madeira", Vector3(-hw - 0.02, h - 0.05, -0.005), Vector3(hw + 0.02, h, dd + 0.025), 0.015, mad.darkened(0.08), true)
	_mb("madeira", Vector3(-hw + 0.03, 0.12, dd), Vector3(hw - 0.03, 0.36, D), pt)
	_mb("metal", Vector3(-0.1, 0.235, D), Vector3(0.1, 0.255, D + 0.02), met)
	for su: float in [-1.0, 1.0]:
		var a0 := -hw + 0.03 if su < 0.0 else 0.006
		var a1 := -0.006 if su < 0.0 else hw - 0.03
		_mb("madeira", Vector3(a0, 0.4, dd), Vector3(a1, h - 0.09, D), pt)
		_mb("madeira", Vector3(a0 + 0.06, 0.5, D), Vector3(a1 - 0.06, h - 0.2, D + 0.01), pt.lightened(0.06))
		_mb("metal", Vector3(su * 0.045 - 0.01, 0.95, D), Vector3(su * 0.045 + 0.01, 1.2, D + 0.025), met)
	_mcol(Vector3(-hw, 0.0, 0.0), Vector3(hw, h, D))

## arquivo de aço com gavetas, puxadores e etiquetas
func _m_arquivo(W: float, D: float, h: float) -> void:
	var hw := W * 0.5
	var cor: Color = [Color(0.45, 0.5, 0.48), Color(0.58, 0.59, 0.6), Color(0.38, 0.44, 0.52)][rmov.randi() % 3]
	var dd := D - 0.02
	_mb("metal", Vector3(-hw, 0.0, 0.0), Vector3(hw, h, dd), cor, 32)
	var ng := 4
	var gh := (h - 0.08) / ng
	for i in ng:
		var y0 := 0.05 + gh * i
		_mb("metal", Vector3(-hw + 0.025, y0 + 0.012, dd), Vector3(hw - 0.025, y0 + gh - 0.012, D), cor.lightened(0.06))
		_mb("metal", Vector3(-0.08, y0 + gh * 0.55, D), Vector3(0.08, y0 + gh * 0.55 + 0.025, D + 0.025), Color(0.72, 0.72, 0.74))
		_mb("pintura", Vector3(-0.05, y0 + gh * 0.74, D), Vector3(0.05, y0 + gh * 0.74 + 0.035, D + 0.004), Color(0.95, 0.93, 0.85))
	_mcol(Vector3(-hw, 0.0, 0.0), Vector3(hw, h, D))

## cofre: corpo de aço, porta grossa com dobradiças, disco do segredo e volante de três braços
func _m_cofre(W: float, D: float, h: float) -> void:
	var hw := W * 0.5
	var cor := Color(0.3, 0.32, 0.34)
	_mb("metal_escuro", Vector3(-hw, 0.0, 0.0), Vector3(hw, h, D - 0.05), cor, 32)
	_mb("metal_escuro", Vector3(-hw + 0.08, 0.1, D - 0.05), Vector3(hw - 0.08, h - 0.1, D), cor.lightened(0.12))
	for yy: float in [0.35, h - 0.55]:
		_mb("metal", Vector3(-hw + 0.03, yy, D - 0.05), Vector3(-hw + 0.11, yy + 0.2, D + 0.025), Color(0.5, 0.5, 0.52))
	var dc := _mp(hw * 0.35, 1.1, D)
	K.tubo("metal", P(dc), P(dc + _mv * 0.05), 0.11, 12, Color(0.72, 0.72, 0.7))
	var cv := _mp(-hw * 0.25, 1.1, D)
	K.tubo("metal", P(cv), P(cv + _mv * 0.08), 0.045, 8, Color(0.62, 0.62, 0.62))
	for k in 3:
		var ang := TAU * k / 3.0 + 0.4
		var dr := _mu * cos(ang) + Vector3(0, sin(ang), 0)
		K.tubo("metal", P(cv + _mv * 0.07), P(cv + _mv * 0.07 + dr * 0.24), 0.016, 5, Color(0.78, 0.78, 0.75))
	_mcol(Vector3(-hw, 0.0, 0.0), Vector3(hw, h, D))

## sofá: pés de madeira, base, encosto, braços macios e almofadas do assento e do encosto
func _m_sofa(W: float, D: float, h: float) -> void:
	var hw := W * 0.5
	var cor: Color = MOV_SOFA[rmov.randi() % MOV_SOFA.size()]
	var esc := cor.darkened(0.16)
	var ab := 0.17
	var hs := 0.42
	for su: float in [-1.0, 1.0]:
		for vv: float in [0.07, D - 0.07]:
			var pu := su * (hw - 0.08)
			_mb("madeira_escura", Vector3(pu - 0.025, 0.0, vv - 0.025), Vector3(pu + 0.025, 0.09, vv + 0.025), Color(0.6, 0.48, 0.38), 48)
	_mb("tecido", Vector3(-hw + ab, 0.08, 0.0), Vector3(hw - ab, hs - 0.1, D - 0.03), esc, 32)
	_mbs("tecido", Vector3(-hw + ab, hs - 0.1, 0.0), Vector3(hw - ab, h, 0.17), 0.04, esc)
	for su: float in [-1.0, 1.0]:
		var a0 := -hw if su < 0.0 else hw - ab
		_mbs("tecido", Vector3(a0, 0.08, 0.0), Vector3(a0 + ab, 0.63, D), 0.06, cor, true)
	var na := 3 if W - 2.0 * ab > 1.5 else 2
	var lu := (W - 2.0 * ab) / na
	for i in na:
		var a0 := -hw + ab + lu * i
		_mbs("tecido", Vector3(a0 + 0.008, hs - 0.1, 0.17), Vector3(a0 + lu - 0.008, hs + 0.03, D - 0.01), 0.05, cor)
		_mbs("tecido", Vector3(a0 + 0.015, hs + 0.03, 0.13), Vector3(a0 + lu - 0.015, h - 0.01, 0.31), 0.065, cor.lightened(0.04))
	_mcol(Vector3(-hw, 0.0, 0.0), Vector3(hw, hs, D))
	_mcol(Vector3(-hw, hs, 0.0), Vector3(hw, h, 0.25))

## balcão: de cozinha (portas, tampo de pedra, pia com torneira) ou de loja (frente de réguas, tampo, caixa registradora)
func _m_balcao(W: float, D: float, h: float, ex: Dictionary) -> void:
	var hw := W * 0.5
	if ex.get("coz", false):
		var cor: Color = [Color(0.94, 0.92, 0.86), Color(0.62, 0.75, 0.7), Color(0.8, 0.64, 0.48), Color(0.56, 0.63, 0.74)][rmov.randi() % 4]
		_mb("madeira_escura", Vector3(-hw + 0.02, 0.0, 0.0), Vector3(hw - 0.02, 0.1, D - 0.07), Color(0.3, 0.27, 0.24), 48)
		_mb("pintura", Vector3(-hw, 0.1, 0.0), Vector3(hw, h - 0.04, D - 0.02), cor, 32)
		_mb("ceramica", Vector3(-hw - 0.01, h - 0.04, 0.0), Vector3(hw + 0.01, h, D + 0.025), Color(0.86, 0.85, 0.82))
		var np := maxi(1, int(W / 0.55))
		var pw := (W - 0.04) / np
		for i in np:
			var a0 := -hw + 0.02 + pw * i
			_mb("pintura", Vector3(a0 + 0.008, 0.14, D - 0.02), Vector3(a0 + pw - 0.008, h - 0.08, D), cor.lightened(0.08))
			var hu := a0 + pw - 0.07 if i % 2 == 0 else a0 + 0.07
			_mb("metal", Vector3(hu - 0.01, h - 0.3, D), Vector3(hu + 0.01, h - 0.16, D + 0.02), Color(0.8, 0.8, 0.78))
		if W > 1.1:
			var su := rmov.randf_range(-hw + 0.45, hw - 0.45)
			_mb("metal", Vector3(su - 0.3, h, 0.1), Vector3(su + 0.3, h + 0.012, D - 0.08), Color(0.72, 0.74, 0.76), 32)
			_mb("metal_escuro", Vector3(su - 0.25, h + 0.012, 0.14), Vector3(su + 0.25, h + 0.015, D - 0.12), Color(0.55, 0.57, 0.6), 32)
			var tq := _mp(su, h, 0.07)
			K.tubo("metal", P(tq), P(tq + Vector3(0, 0.26, 0)), 0.014, 6, Color(0.82, 0.82, 0.82), false)
			K.tubo("metal", P(tq + Vector3(0, 0.26, 0)), P(tq + Vector3(0, 0.25, 0) + _mv * 0.17), 0.012, 6, Color(0.82, 0.82, 0.82))
	else:
		var mad: Color = MOV_MAD[rmov.randi() % MOV_MAD.size()]
		_mb("madeira_escura", Vector3(-hw + 0.03, 0.0, 0.05), Vector3(hw - 0.03, 0.1, D - 0.07), mad.darkened(0.3), 48)
		_mb("madeira", Vector3(-hw, 0.1, 0.0), Vector3(hw, h - 0.05, D - 0.03), mad, 32)
		var nr := maxi(2, int(W / 0.6))
		for i in nr + 1:
			var uu := -hw + 0.03 + (W - 0.06) * i / nr
			_mb("madeira", Vector3(uu - 0.025, 0.1, D - 0.03), Vector3(uu + 0.025, h - 0.05, D), mad.darkened(0.1), 48)
		_mbs("pintura", Vector3(-hw - 0.03, h - 0.05, -0.005), Vector3(hw + 0.03, h, D + 0.04), 0.012, Color(0.88, 0.86, 0.8), true)
		if ex.get("caixa", false):
			var ru := rmov.randf_range(-hw + 0.35, hw - 0.35)
			_mbs("plastico", Vector3(ru - 0.18, h, 0.12), Vector3(ru + 0.18, h + 0.1, 0.48), 0.02, Color(0.26, 0.27, 0.29))
			_mb("plastico", Vector3(ru - 0.14, h + 0.1, 0.14), Vector3(ru + 0.14, h + 0.24, 0.2), Color(0.2, 0.2, 0.22), 32)
	_mcol(Vector3(-hw, 0.0, 0.0), Vector3(hw, h, D))

## prateleira de loja na parede: rodapé, fundo, laterais, prateleiras e produtos coloridos
func _m_gondola(W: float, D: float, h: float) -> void:
	var hw := W * 0.5
	var cm := Color(0.8, 0.81, 0.79)
	_mb("metal", Vector3(-hw, 0.0, 0.0), Vector3(hw, 0.12, D), cm.darkened(0.12), 32)
	_mb("metal", Vector3(-hw, 0.12, 0.0), Vector3(hw, h, 0.04), cm)
	for su: float in [-1.0, 1.0]:
		var a0 := -hw if su < 0.0 else hw - 0.03
		_mb("metal", Vector3(a0, 0.0, 0.0), Vector3(a0 + 0.03, h, D), cm.darkened(0.06), 32)
	var ys := [0.12, 0.5, 0.88, 1.26]
	for i in ys.size():
		var y0: float = ys[i]
		if i > 0:
			_mb("metal", Vector3(-hw + 0.03, y0, 0.04), Vector3(hw - 0.03, y0 + 0.03, D), cm.lightened(0.05))
		var top := y0 + (0.03 if i > 0 else 0.0)
		var uu := -hw + 0.06
		while uu < hw - 0.14:
			var pw := rmov.randf_range(0.12, 0.26)
			if uu + pw > hw - 0.05:
				break
			var ph := rmov.randf_range(0.14, 0.3)
			var cor := Color.from_hsv(rmov.randf(), rmov.randf_range(0.2, 0.5), rmov.randf_range(0.5, 0.85))
			if rmov.randf() < 0.3:
				cor = Color(0.62, 0.48, 0.33).lightened(rmov.randf_range(0.0, 0.2))
			_mb("plastico", Vector3(uu, top, 0.08), Vector3(uu + pw, top + ph, D - rmov.randf_range(0.03, 0.12)), cor, 32)
			uu += pw + rmov.randf_range(0.01, 0.04)
	_mcol(Vector3(-hw, 0.0, 0.0), Vector3(hw, h, D))

## geladeira: corpo arredondado, duas portas (congelador em cima) e puxadores
func _m_geladeira(W: float, D: float, h: float) -> void:
	var hw := W * 0.5
	var cor: Color = [Color(0.96, 0.96, 0.94), Color(0.92, 0.92, 0.9), Color(0.74, 0.76, 0.78), Color(0.86, 0.3, 0.26)][rmov.randi() % 4]
	_mbs("tinta", Vector3(-hw, 0.02, 0.0), Vector3(hw, h, D - 0.04), 0.03, cor)
	var hf := h * 0.66
	_mbs("tinta", Vector3(-hw + 0.01, 0.05, D - 0.045), Vector3(hw - 0.01, hf - 0.012, D), 0.015, cor.darkened(0.03))
	_mbs("tinta", Vector3(-hw + 0.01, hf + 0.012, D - 0.045), Vector3(hw - 0.01, h - 0.02, D), 0.015, cor.darkened(0.03))
	_mb("metal", Vector3(hw - 0.09, hf - 0.48, D), Vector3(hw - 0.065, hf - 0.1, D + 0.035), Color(0.72, 0.72, 0.72))
	_mb("metal", Vector3(hw - 0.09, hf + 0.08, D), Vector3(hw - 0.065, hf + 0.32, D + 0.035), Color(0.72, 0.72, 0.72))
	_mcol(Vector3(-hw, 0.0, 0.0), Vector3(hw, h, D))

## fogão: corpo, porta do forno com vidro escuro e puxador, painel de botões e quatro bocas
func _m_fogao(W: float, D: float, h: float) -> void:
	var hw := W * 0.5
	var cor := Color(0.9, 0.9, 0.89) if rmov.randf() < 0.6 else Color(0.6, 0.62, 0.64)
	_mb("tinta", Vector3(-hw, 0.0, 0.0), Vector3(hw, h, D - 0.02), cor, 32)
	_mb("metal_escuro", Vector3(-hw + 0.05, 0.12, D - 0.02), Vector3(hw - 0.05, h - 0.2, D), Color(0.2, 0.2, 0.22))
	_mb("metal", Vector3(-hw + 0.08, h - 0.17, D), Vector3(hw - 0.08, h - 0.15, D + 0.03), Color(0.82, 0.82, 0.82))
	_mb("pintura", Vector3(-hw, h, 0.0), Vector3(hw, h + 0.15, 0.05), cor.darkened(0.06))
	for k in 4:
		var bu := -hw + 0.1 + (W - 0.2) * k / 3.0
		K.tubo("plastico", P(_mp(bu, h + 0.075, 0.05)), P(_mp(bu, h + 0.075, 0.075)), 0.02, 6, Color(0.15, 0.15, 0.15))
	for su: float in [-1.0, 1.0]:
		for sv: float in [0.0, 1.0]:
			var bp := _mp(su * W * 0.22, h, 0.2 + sv * (D - 0.36))
			K.cilindro("metal_escuro", P(bp), 0.075, 0.022, 8, Color(0.16, 0.16, 0.17))
	_mcol(Vector3(-hw, 0.0, 0.0), Vector3(hw, h + 0.15, D))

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
	var c_porta: Color = [Color(0.62, 0.16, 0.14), Color(0.2, 0.36, 0.5), Color(0.22, 0.42, 0.34), Color(0.84, 0.6, 0.2)][rng.randi() % 4]
	for f in n:
		var y0 := f * AND
		var y1 := y0 + AND
		var fr := []
		for i in nq:
			var xc := x_in0 + qw * (i + 0.5)
			fr.append({"c": xc - qw * 0.22, "w": PW, "b": 0.0, "t": PH, "tipo": "porta", "sem_degrau": true})
			fr.append({"c": xc + qw * 0.2, "w": 1.2, "b": 0.95, "t": 2.35, "tipo": "janela", "ven": false})
		var bk := []
		for i in nq:
			bk.append({"c": x_in0 + qw * (i + 0.5), "w": 1.2, "b": 0.95, "t": 2.35, "tipo": "janela"})
		var cm0 := c_mold
		c_mold = c_porta
		parede(0, hd - EP * 0.5, -hw, hw, y0, y1, EP, 1, fr)
		c_mold = cm0
		parede(0, -hd + EP * 0.5, -hw, hw, y0, y1, EP, -1, bk)
		parede(1, -hw + EP * 0.5, -hd + EP, hd - EP, y0, y1, EP, -1, [])
		parede(1, hw - EP * 0.5, -hd + EP, hd - EP, y0, y1, EP, 1, [])
		# número de cada quarto do lado da porta, faixa colorida em volta da porta e ar-condicionado nos fundos
		for i in nq:
			var xc := x_in0 + qw * (i + 0.5)
			var num := f * nq + i + 1
			if num <= 16:
				var cn := Rect2(((num - 1) % 8) / 8.0 + 0.004, 0.25 + float((num - 1) / 8) / 16.0 + 0.003, 1.0 / 8.0 - 0.008, 1.0 / 16.0 - 0.006)
				var xn := xc - qw * 0.22 + PW * 0.5 + 0.34
				bx(["metal_escuro", "metal_escuro", "letreiros", "metal_escuro", "metal_escuro", "metal_escuro"], Vector3(xn - 0.18, y0 + 1.52, hd), Vector3(xn + 0.18, y0 + 1.7, hd + 0.03), false, Color.WHITE, {"uvr": cn, "skip": 8})
			var xa := x_in0 + qw * (i + 0.5) + 0.75
			var ar := ["tinta", "tinta", "tinta", "detalhes", "tinta", "tinta"]
			bx(ar, Vector3(xa - 0.32, y0 + 1.55, -hd - 0.45), Vector3(xa + 0.32, y0 + 2.1, -hd), false, Color(0.88, 0.86, 0.8), {"uvr": RD_AR, "cols": [Color(0.88, 0.86, 0.8), Color(0.88, 0.86, 0.8), Color(0.88, 0.86, 0.8), Color.WHITE, Color(0.88, 0.86, 0.8), Color(0.88, 0.86, 0.8)], "skip": 4})
			bx(_g6("metal_escuro"), Vector3(xa - 0.3, y0 + 1.48, -hd - 0.4), Vector3(xa + 0.3, y0 + 1.55, -hd), false, Color.WHITE, {"skip": 4})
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
	bx(["concreto", "concreto", "concreto", "concreto", "ceramica", "concreto"], Vector3(-hw, gy - 1.6, z0), Vector3(hw + 1.4, 0.0, z1), true, Color(0.92, 0.9, 0.86))
	bx(_w6("concreto"), Vector3(-hw + 0.3, gy - 1.6, z1), Vector3(hw - 0.3, -0.2, z1 + 0.45), true, Color(0.86, 0.84, 0.8))
	for f in range(1, n + 1):
		var yy := f * AND
		laje(Rect2(-hw, z0, w + 1.4, vr), yy, LAJE, [], "ceramica" if f < n else laje_m, "concreto")
		bx(_w6(ext), Vector3(-hw, yy - LAJE - 0.2, z1 - 0.1), Vector3(hw + 1.4, yy, z1), true, c_ext)
		# faixa colorida na beirada do corredor (cor das portas)
		bx(_g6("tinta"), Vector3(-hw - 0.01, yy - LAJE - 0.12, z1), Vector3(hw + 1.41, yy - LAJE + 0.02, z1 + 0.02), false, c_porta, {"skip": 8})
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
	# letreiro alto em cima da laje (dois postes, "MOTEL ESTRELA" dos dois lados, estrela em cima)
	var topo := n * AND
	var lx := -hw * 0.45
	var lg := minf(7.5, w * 0.3)
	var lh := lg / 4.0
	var yl := topo + 1.6
	for sx: float in [-0.35, 0.35]:
		bx(_g6("tinta"), Vector3(lx + sx * lg - 0.08, topo, -0.08), Vector3(lx + sx * lg + 0.08, yl, 0.08), true, Color(0.3, 0.3, 0.32), {"skip": 32})
	bx(["tinta", "tinta", "letreiros", "letreiros", "tinta", "tinta"], Vector3(lx - lg * 0.5, yl, -0.15), Vector3(lx + lg * 0.5, yl + lh, 0.15), false, Color.WHITE,
		{"uvr": Rect2(0.0, 1.0 / 8.0 + 0.004, 1.0, 1.0 / 8.0 - 0.008), "cols": [Color(0.66, 0.12, 0.16), Color(0.66, 0.12, 0.16), Color.WHITE, Color.WHITE, Color(0.98, 0.82, 0.27), Color(0.98, 0.82, 0.27)]})
	var st := Vector3(lx + lg * 0.5 - 0.4, yl + lh + 0.55, 0.0)
	bx_rot(_g6("tinta"), st, Vector3(0.62, 0.62, 0.12), 0.0, false, Color(1.0, 0.85, 0.25))
	K.caixa("tinta", T * Transform3D(Basis(Vector3(0, 0, 1), PI * 0.25), st), Vector3(0.62, 0.62, 0.14), Color(1.0, 0.85, 0.25))
	# placa "VAGAS · TV · AR" num poste na ponta do corredor
	var px := -hw - 0.35
	var pz := z1 - 0.3
	bx(_g6("tinta"), Vector3(px - 0.09, gy, pz - 0.09), Vector3(px + 0.09, 4.4, pz + 0.09), true, Color(0.3, 0.3, 0.32), {"skip": 32})
	bx(["tinta", "tinta", "letreiros", "letreiros", "tinta", "tinta"], Vector3(px - 1.6, 3.65, pz - 0.1), Vector3(px + 0.05, 3.86, pz + 0.1), false, Color.WHITE,
		{"uvr": Rect2(0.0, 4.0 / 8.0 + 0.004, 1.0, 1.0 / 8.0 - 0.008), "cols": [Color(0.12, 0.12, 0.14), Color(0.12, 0.12, 0.14), Color.WHITE, Color.WHITE, Color(0.12, 0.12, 0.14), Color(0.12, 0.12, 0.14)]})
	# máquina de refrigerante no começo do corredor de baixo
	bx(_g6("tinta"), Vector3(-hw + 0.1, 0.0, z0 + 0.1), Vector3(-hw + 0.9, 1.8, z0 + 0.85), true, Color(0.72, 0.12, 0.12), {"skip": 32})
	bx(_g6("pintura"), Vector3(-hw + 0.92, 0.9, z0 + 0.15), Vector3(-hw + 0.94, 1.65, z0 + 0.8), false, Color(0.95, 0.95, 0.9))
	_mobilia()

# ================================================================ barraco, trailer, ruína
## roda (pneu + aro): centro c local, eixo ax local (direção do eixo), raio r, largura lw; t = trator (aro colorido)
func _roda(c: Vector3, ax: Vector3, r: float, lw: float, aro := Color(0.85, 0.85, 0.83), t := false, seg := 8) -> void:
	var a := c - ax * lw * 0.5
	var bq := c + ax * lw * 0.5
	K.tubo("borracha", P(a), P(bq), r, seg, Color.WHITE, false)
	var reg: Array = RD_RODA_T if t else RD_RODA
	var uc: Vector2 = reg[0]
	var ur: float = reg[1]
	var up := Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT
	var x := up.cross(ax).normalized()
	var y := ax.cross(x).normalized()
	for lado: float in [-1.0, 1.0]:
		var p0 := c + ax * (lw * 0.5 * lado)
		var nw := (T.basis * (ax * lado)).normalized()
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var d0 := x * cos(a0) + y * sin(a0)
			var d1 := x * cos(a1) + y * sin(a1)
			K.tri("detalhes", P(p0), P(p0 + d0 * r), P(p0 + d1 * r), nw, uc, uc + Vector2(cos(a0), -sin(a0)) * ur, uc + Vector2(cos(a1), -sin(a1)) * ur, aro)

func barraco() -> void:
	_base(Rect2(-hw, -hd, w, d))
	var y1 := 2.6
	if rng.randf() < 0.45:
		c_ext = [Color(0.66, 0.78, 0.86), Color(0.72, 0.84, 0.7), Color(0.9, 0.7, 0.62), Color(0.92, 0.86, 0.66)][rng.randi() % 4]
	var px := rng.randf_range(-hw + 1.0, hw - 1.0)
	var fr := [{"c": px, "w": PW, "b": 0.0, "t": PH, "tipo": "porta"}]
	var lf := []
	if d > 4.5:
		lf.append({"c": 0.0, "w": 1.2, "b": 0.9, "t": 2.25, "tipo": "janela", "ven": false})
	parede(0, hd - EP * 0.5, -hw, hw, 0.0, y1, 0.1, 1, fr)
	parede(0, -hd + EP * 0.5, -hw, hw, 0.0, y1, 0.1, -1, [])
	parede(1, -hw + EP * 0.5, -hd + EP, hd - EP, 0.0, y1, 0.1, -1, lf)
	parede(1, hw - EP * 0.5, -hd + EP, hd - EP, 0.0, y1, 0.1, 1, [{"c": 0.0, "w": 1.2, "b": 0.9, "t": 2.25, "tipo": "janela", "ven": false}])
	# meia-água de zinco caindo para a frente (fundos mais altos), chapas remendadas, pedras e pneus segurando
	var yf := y1 + 0.06
	var yb := y1 + 0.75
	var ov := 0.4
	var D := Vector3(-hw - 0.3, yf - ov * (yb - yf) / d, hd + ov)
	var C := Vector3(hw + 0.3, yf - ov * (yb - yf) / d, hd + ov)
	var B := Vector3(hw + 0.3, yb + ov * (yb - yf) / d, -hd - ov)
	var A := Vector3(-hw - 0.3, yb + ov * (yb - yf) / d, -hd - ov)
	var nl := Vector3(0, d, yb - yf).normalized()
	var ev := (A - D).normalized()
	bx(_g6("madeira"), Vector3(-hw, y1, -hd), Vector3(hw, yb, -hd + 0.1), false, c_ext)
	var ct := Color(0.82, 0.8, 0.76) if rng.randf() < 0.6 else Color(0.86, 0.66, 0.5)
	_gplano("zinco", A, B, C, D, nl, Vector3(1, 0, 0), ev, ct, D)
	_gplano("madeira", A - nl * 0.05, B - nl * 0.05, C - nl * 0.05, D - nl * 0.05, -nl, Vector3(1, 0, 0), ev, Color(0.7, 0.64, 0.58), D)
	K.col_quad(P(A), P(B), P(C), P(D))
	for zz: float in [hd + ov, -hd - ov]:
		var yy := D.y if zz > 0.0 else A.y
		bx(_g6("madeira_escura"), Vector3(-hw - 0.32, yy - 0.16, zz - 0.04), Vector3(hw + 0.32, yy + 0.02, zz + 0.02), false)
	# empena: triângulos de madeira entre a parede e o telhado dos lados
	for s: float in [-1.0, 1.0]:
		var xs := s * (hw - 0.05)
		K.tri_w("madeira", P(Vector3(xs, y1, hd - 0.05)), P(Vector3(xs, y1, -hd + 0.05)), P(Vector3(xs, yb - 0.03, -hd + 0.05)), (T.basis * Vector3(s, 0, 0)).normalized(), c_ext)
		K.tri_w("madeira", P(Vector3(xs, y1, hd - 0.05)), P(Vector3(xs, y1, -hd + 0.05)), P(Vector3(xs, yb - 0.03, -hd + 0.05)), (T.basis * Vector3(-s, 0, 0)).normalized(), Color(0.8, 0.74, 0.66))
	for k in 1 + rng.randi() % 3:
		var cx := rng.randf_range(-hw + 0.6, hw - 0.6)
		var cz := rng.randf_range(-hd + 0.4, hd - 0.4)
		var lw := rng.randf_range(0.8, 1.4)
		var ld := rng.randf_range(0.9, 1.6)
		var t := (cz + hd + ov) / (d + 2 * ov)
		var o := D + (A - D) * t + Vector3(0, 0.03, 0)
		var q0 := Vector3(cx - lw * 0.5, o.y, cz)
		var dv := ev * ld
		_gplano("zinco", q0 + dv * 0.5, q0 + Vector3(lw, 0, 0) + dv * 0.5, q0 + Vector3(lw, 0, 0) - dv * 0.5, q0 - dv * 0.5, nl, Vector3(1, 0, 0), ev, Color(0.95, 0.55, 0.34) if k % 2 == 0 else Color(0.6, 0.62, 0.62))
	for k in 2:
		var cx := rng.randf_range(-hw + 0.8, hw - 0.8)
		var cz := rng.randf_range(-hd + 0.5, hd - 0.5)
		var t := (cz + hd + ov) / (d + 2 * ov)
		var o := D + (A - D) * t
		if k == 0:
			K.tubo("borracha", P(Vector3(cx, o.y + 0.02, cz)), P(Vector3(cx, o.y + 0.2, cz)), 0.3, 7, Color.WHITE, false)
		else:
			K.pedra("pedra", P(Vector3(cx, o.y, cz)), 0.22, rng.randi(), 0.6, 0)
	# chaminé do fogão
	var cc := Vector3(-hw + 0.8, 0.0, -hd + 0.8)
	K.tubo("tinta", P(cc + Vector3(0, 1.2, 0)), P(cc + Vector3(0, yb + 0.9, 0)), 0.08, 6, Color(0.3, 0.3, 0.3), false)
	K.tubo("tinta", P(cc + Vector3(0, yb + 0.9, 0)), P(cc + Vector3(0, yb + 1.05, 0)), 0.16, 6, Color(0.25, 0.25, 0.25), true, 0.02)
	# coisas do lado de fora: tambor, caixote, galão
	var lado := -1.0 if px > 0.0 else 1.0
	_gtambor(Vector3(lado * (hw - 0.5), gy + 0.05, hd + 0.55), GP_TAMBOR[rng.randi() % GP_TAMBOR.size()])
	_gcaixote(Vector3(lado * (hw - 1.4), gy + 0.05, hd + 0.6), rng.randf_range(-0.3, 0.3), Vector3(0.7, 0.55, 0.55), rng.randi() % 2)
	if rng.randf() < 0.5:
		K.cilindro("plastico", P(Vector3(-lado * (hw + 0.55), gy, -hd + 0.9)), 0.45, 1.0, 8, Color(0.25, 0.45, 0.75), true)
		_col(Vector3(-lado * (hw + 0.55) - 0.45, gy, -hd + 0.45), Vector3(-lado * (hw + 0.55) + 0.45, gy + 1.0, -hd + 1.35))
	quartos.append([0, Rect2(-hw + EP, -hd + EP, w - 2 * EP, d - 2 * EP), "galpao" if rng.randf() < 0.5 else "casa"])
	_mobilia()

func trailer() -> void:
	# caixa de metal sobre rodas, piso a 0,4 m acima do piso do layout
	var y0 := 0.4
	var y1 := y0 + 2.4
	bx(_w6("metal_escuro"), Vector3(-hw + 0.3, gy - 0.1, -hd + 0.3), Vector3(hw - 0.3, y0, hd - 0.3), true, Color(0.4, 0.4, 0.4))
	for xr: float in [-hw * 0.12, hw * 0.12]:
		for s: float in [-1.0, 1.0]:
			_roda(Vector3(xr, gy + 0.36, s * (hd - 0.32)), Vector3(0, 0, 1), 0.36, 0.24)
	bx(["aluminio", "aluminio", "aluminio", "aluminio", "piso_madeira", "metal"], Vector3(-hw, y0, -hd), Vector3(hw, y0 + 0.1, hd), true, Color(0.95, 0.95, 0.95))
	var px := rng.randf_range(-hw + 1.2, hw - 1.2)
	var fr := [{"c": px, "w": PW, "b": 0.0, "t": PH, "tipo": "porta", "sem_degrau": true}]
	for c in vagas(-hw + 0.4, hw - 0.4, [Vector2(px - 0.6, px + 0.6)], 1.2, 2.8, 0.5):
		fr.append({"c": c, "w": 1.2, "b": 0.85, "t": 2.1, "tipo": "janela", "ven": false})
	var cores: Array[Color] = [Color(0.95, 0.95, 0.92), Color(0.82, 0.9, 0.95), Color(0.95, 0.88, 0.76)]
	var cor: Color = cores[rng.randi() % 3]
	var cfx: Color = [Color(0.2, 0.42, 0.62), Color(0.7, 0.24, 0.16), Color(0.24, 0.5, 0.36), Color(0.86, 0.56, 0.16)][rng.randi() % 4]
	parede(0, hd - 0.06, -hw, hw, y0 + 0.1, y1, 0.12, 1, fr, "aluminio", "plastico", cor)
	parede(0, -hd + 0.06, -hw, hw, y0 + 0.1, y1, 0.12, -1, [{"c": 0.0, "w": 1.2, "b": 0.85, "t": 2.1, "tipo": "janela", "ven": false}], "aluminio", "plastico", cor)
	parede(1, -hw + 0.06, -hd + 0.12, hd - 0.12, y0 + 0.1, y1, 0.12, -1, [], "aluminio", "plastico", cor)
	parede(1, hw - 0.06, -hd + 0.12, hd - 0.12, y0 + 0.1, y1, 0.12, 1, [], "aluminio", "plastico", cor)
	# teto com a borda arredondada (frisos) e faixas coloridas na lataria
	bx(["aluminio", "aluminio", "aluminio", "aluminio", "aluminio", "plastico"], Vector3(-hw - 0.05, y1, -hd - 0.05), Vector3(hw + 0.05, y1 + 0.15, hd + 0.05), true, cor)
	for s: float in [-1.0, 1.0]:
		K.tubo("tinta", P(Vector3(-hw - 0.02, y1 + 0.08, s * (hd + 0.02))), P(Vector3(hw + 0.02, y1 + 0.08, s * (hd + 0.02))), 0.1, 5, cor * Color(0.96, 0.96, 0.96), false)
		var buracos := [Vector2(px - 0.72, px + 0.72)] if s > 0.0 else []
		_gfaixa(0, s * hd, -hw, hw, y0 + 0.55, y0 + 0.78, 0.02, int(s), buracos, "tinta", cfx)
		_gfaixa(0, s * hd, -hw, hw, y0 + 0.86, y0 + 0.92, 0.02, int(s), buracos, "tinta", cfx)
	# ar-condicionado no teto, toldo listrado em cima da porta, cambão com botijões na frente
	bx(["tinta", "tinta", "detalhes", "tinta", "tinta", "tinta"], Vector3(-0.6, y1 + 0.15, -0.5), Vector3(0.6, y1 + 0.55, 0.5), false, Color(0.9, 0.9, 0.88), {"uvr": RD_GRELHA, "cols": [Color(0.9, 0.9, 0.88), Color(0.9, 0.9, 0.88), Color.WHITE, Color(0.9, 0.9, 0.88), Color(0.9, 0.9, 0.88), Color(0.9, 0.9, 0.88)]})
	var ta := Vector3(px - 1.3, y0 + 2.25, hd + 0.02)
	var tb := Vector3(px + 1.3, y0 + 2.25, hd + 0.02)
	_gplano("lona", ta, tb, tb + Vector3(0, -0.45, 1.5), ta + Vector3(0, -0.45, 1.5), Vector3(0, 1.5, 0.45).normalized(), Vector3(1, 0, 0), Vector3(0, 0.29, -0.96), Color.WHITE, ta)
	_gplano("lona", ta, tb, tb + Vector3(0, -0.45, 1.5), ta + Vector3(0, -0.45, 1.5), -Vector3(0, 1.5, 0.45).normalized(), Vector3(1, 0, 0), Vector3(0, 0.29, -0.96), Color(0.8, 0.8, 0.8), ta)
	for sx: float in [-1.25, 1.25]:
		K.viga("tinta", P(Vector3(px + sx, gy, hd + 1.48)), P(Vector3(px + sx, y0 + 1.8, hd + 1.48)), 0.04, 0.04, Color(0.6, 0.6, 0.6))
	var hx := -hw
	K.viga("tinta", P(Vector3(hx, 0.1, -hd + 0.5)), P(Vector3(hx - 0.85, 0.05, 0.0)), 0.08, 0.1, Color(0.25, 0.25, 0.25))
	K.viga("tinta", P(Vector3(hx, 0.1, hd - 0.5)), P(Vector3(hx - 0.85, 0.05, 0.0)), 0.08, 0.1, Color(0.25, 0.25, 0.25))
	bx(_g6("tinta"), Vector3(hx - 0.78, gy, -0.05), Vector3(hx - 0.68, 0.1, 0.05), false, Color(0.3, 0.3, 0.3))
	for zz: float in [-0.25, 0.25]:
		K.cilindro("tinta", P(Vector3(hx - 0.35, 0.12, zz)), 0.15, 0.55, 8, Color(0.92, 0.92, 0.9), true, 0.1)
	# degraus da porta
	bx(_w6("metal_escuro"), Vector3(px - 0.5, gy, hd), Vector3(px + 0.5, y0 * 0.5, hd + 0.5), true)
	# cama no fundo do lado oposto ao da porta (não tampa a entrada) e a cozinha na outra ponta
	K.alvo = "inte"
	var sx := -1.0 if px > 0.0 else 1.0
	_movel("cama", Vector3(sx * (hw - 1.12), y0 + 0.1, 0.0), Vector2(2.0, 1.0), 0.5, 3 if sx > 0.0 else 2)
	_movel("balcao", Vector3(-sx * (hw - 1.4), y0 + 0.1, -hd + 0.42), Vector2(2.4, 0.6), 0.9, 0, {"coz": true})
	K.alvo = "pred"
	_loot(Vector3(0.0, y0 + 0.1, 0.0))

func ruina() -> void:
	_base(Rect2(-hw, -hd, w, d))
	var hb := rng.randf_range(2.0, 3.0)
	# paredes com o topo quebrado: pedaços de altura variável (em degraus), alguns faltando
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
			else:
				# toco da parede que caiu
				_ruina_peca(int(L[0]), float(L[1]), x, x + seg, rng.randf_range(0.2, 0.5), int(L[4]))
			x += seg
	# entulho: montes de tijolo/reboco caídos (encostados nas paredes) e pedaços soltos
	var mt := "tijolo" if ext != "adobe" else "adobe"
	for i in rng.randi_range(3, 6):
		var c := Vector3(rng.randf_range(-hw + 1.0, hw - 1.0), -0.05, rng.randf_range(-hd + 1.0, hd - 1.0))
		if rng.randf() < 0.6:
			if rng.randf() < 0.5:
				c.x = signf(c.x) * (hw - EP - rng.randf_range(0.4, 0.9))
			else:
				c.z = signf(c.z) * (hd - EP - rng.randf_range(0.4, 0.9))
		var r := rng.randf_range(0.6, 1.1)
		K.pedra(mt, P(c), r, rng.randi(), 0.42, 0, Color(0.92, 0.86, 0.8))
		if r > 0.85:
			_col(c + Vector3(-r * 0.5, 0, -r * 0.5), c + Vector3(r * 0.5, r * 0.32, r * 0.5))
	for i in rng.randi_range(3, 6):
		var c := Vector3(rng.randf_range(-hw + 1, hw - 1), 0.0, rng.randf_range(-hd + 1, hd - 1))
		var s := Vector3(rng.randf_range(0.3, 0.8), rng.randf_range(0.12, 0.35), rng.randf_range(0.25, 0.6))
		bx_rot(_w6(ext), c + Vector3(0, s.y * 0.5, 0), s, rng.randf() * TAU, false, c_ext * 0.9)
	# vigas caídas
	for i in rng.randi_range(1, 3):
		var a := Vector3(rng.randf_range(-hw + 1, hw - 1), 0.1, rng.randf_range(-hd + 1, hd - 1))
		var e := a + Vector3(rng.randf_range(-2.5, 2.5), rng.randf_range(0.3, 1.6), rng.randf_range(-2.5, 2.5))
		K.viga("madeira_escura", P(a), P(e), 0.18, 0.18)
	quartos.append([0, Rect2(-hw + EP, -hd + EP, w - 2 * EP, d - 2 * EP), "galpao"])
	_mobilia()

## pedaço de parede da ruína: topo quebrado em degraus (2 blocos de alturas diferentes + um toco), tijolo aparecendo
## onde o reboco caiu (por dentro, no topo e nas pontas)
func _ruina_peca(ax: int, pc: float, a0: float, a1: float, h: float, fora: int) -> void:
	var tij := "tijolo" if ext != "adobe" else "adobe"
	var mi := inn if rng.randf() < 0.5 else tij
	var ci := Color(0.9, 0.86, 0.8) if mi == inn else Color(0.95, 0.9, 0.86)
	var mats := []
	var cols := []
	if ax == 0:
		mats = [tij, tij, ext if fora > 0 else mi, mi if fora > 0 else ext, tij, tij]
	else:
		mats = [ext if fora > 0 else mi, mi if fora > 0 else ext, tij, tij, tij, tij]
	for i in 6:
		cols.append(c_ext if mats[i] == ext else ci)
	var L := a1 - a0
	if L < 1.0 or h < 0.8:
		bx(mats, _pp(ax, pc, a0, 0.0, -EP * 0.5), _pp(ax, pc, a1, h, EP * 0.5), true, Color.WHITE, {"cols": cols, "skip": 32})
		return
	var m := a0 + L * rng.randf_range(0.35, 0.65)
	var h2 := h * rng.randf_range(0.55, 0.9)
	var alto := rng.randf() < 0.5
	var ha := h if alto else h2
	var hb2 := h2 if alto else h
	bx(mats, _pp(ax, pc, a0, 0.0, -EP * 0.5), _pp(ax, pc, m, ha, EP * 0.5), true, Color.WHITE, {"cols": cols, "skip": 32})
	bx(mats, _pp(ax, pc, m, 0.0, -EP * 0.5), _pp(ax, pc, a1, hb2, EP * 0.5), true, Color.WHITE, {"cols": cols, "skip": 32})
	if rng.randf() < 0.6:
		var q0 := a0 + 0.1 if alto else m + 0.1
		var q1 := m - 0.1 if alto else a1 - 0.1
		var qm := q0 + (q1 - q0) * rng.randf_range(0.2, 0.5)
		bx(mats, _pp(ax, pc, q0, h, -EP * 0.42), _pp(ax, pc, qm, h + rng.randf_range(0.15, 0.4), EP * 0.42), false, Color.WHITE, {"cols": cols, "skip": 32})

# ================================================================ galpões (galpão, armazém, oficina, usina, celeiro)
## cores dos galpões: fechamento de chapa, rufos/calhas/portões, estrutura de aço
## paletas dos galpões: [fechamento, rufos/calhas, portões, estrutura de dentro]
const GP_PALETAS := [
	[Color(0.93, 0.93, 0.9), Color(0.3, 0.32, 0.34), Color(0.86, 0.86, 0.84), Color(0.42, 0.46, 0.5)],
	[Color(0.86, 0.88, 0.9), Color(0.22, 0.34, 0.52), Color(0.27, 0.4, 0.6), Color(0.3, 0.42, 0.58)],
	[Color(0.92, 0.86, 0.74), Color(0.58, 0.22, 0.17), Color(0.64, 0.27, 0.2), Color(0.52, 0.27, 0.2)],
	[Color(0.6, 0.69, 0.79), Color(0.92, 0.92, 0.9), Color(0.88, 0.88, 0.86), Color(0.42, 0.46, 0.5)],
	[Color(0.67, 0.75, 0.65), Color(0.92, 0.92, 0.9), Color(0.86, 0.87, 0.83), Color(0.8, 0.64, 0.22)],
	[Color(0.93, 0.93, 0.9), Color(0.27, 0.42, 0.31), Color(0.3, 0.47, 0.35), Color(0.8, 0.64, 0.22)],
	[Color(0.78, 0.5, 0.42), Color(0.92, 0.9, 0.86), Color(0.9, 0.88, 0.84), Color(0.42, 0.46, 0.5)],
	[Color(0.95, 0.92, 0.84), Color(0.3, 0.32, 0.34), Color(0.82, 0.63, 0.2), Color(0.8, 0.64, 0.22)]]
const GP_TAMBOR := [Color(0.18, 0.3, 0.55), Color(0.66, 0.16, 0.12), Color(0.86, 0.64, 0.14), Color(0.24, 0.42, 0.26), Color(0.32, 0.33, 0.34)]

## regiões do atlas "detalhes" (texturas.py detalhes()); "carga" usa o mesmo atlas
const RG_CAIXOTE := [Rect2(0.004, 0.504, 0.242, 0.242), Rect2(0.254, 0.504, 0.242, 0.242)]
const RG_PALETE := [Rect2(0.504, 0.504, 0.242, 0.242), Rect2(0.754, 0.504, 0.242, 0.242)]
const RG_CAIXA := [Rect2(0.004, 0.754, 0.242, 0.242), Rect2(0.254, 0.754, 0.242, 0.242), Rect2(0.504, 0.754, 0.242, 0.242), Rect2(0.754, 0.754, 0.242, 0.242)]
const RD_CONT := Rect2(0.004, 0.004, 0.242, 0.242)
const RD_BOMBA := Rect2(0.254, 0.004, 0.117, 0.242)
const RD_CARRO_F := Rect2(0.379, 0.003, 0.242, 0.056)
const RD_CARRO_T := Rect2(0.379, 0.066, 0.242, 0.056)
const RD_AR := Rect2(0.629, 0.004, 0.117, 0.117)
const RD_INFLAMAVEL := Rect2(0.754, 0.004, 0.117, 0.117)
const RD_TENSAO := Rect2(0.879, 0.004, 0.117, 0.117)
const RD_GRELHA := Rect2(0.629, 0.129, 0.117, 0.117)
const RD_PAINEL := Rect2(0.754, 0.129, 0.242, 0.117)
const RD_JAN_AVIAO := Rect2(0.0, 0.254, 1.0, 0.055)
const RD_MATRICULA := Rect2(0.004, 0.316, 0.492, 0.055)
const RD_CABINE := Rect2(0.504, 0.316, 0.492, 0.055)
const RD_OUTDOOR := [Rect2(0.004, 0.379, 0.492, 0.117), Rect2(0.504, 0.379, 0.492, 0.117)]
## rodas (disco): centro e raio no atlas
const RD_RODA := [Vector2(0.4375, 0.1875), 0.0605]
const RD_RODA_T := [Vector2(0.5625, 0.1875), 0.0605]

func _g6(m: String) -> Array:
	return [m, m, m, m, m, m]

## ponto local na parede: a = ao longo, y, s = afastado do plano (igual ao _pp)
func _gpp(ax: int, pc: float, a: float, y: float, s := 0.0) -> Vector3:
	return Vector3(a, y, pc + s) if ax == 0 else Vector3(pc + s, y, a)

## quadrilátero local com UV dado; n0 = normal local
func _gq(m: String, a: Vector3, bq: Vector3, c: Vector3, dq: Vector3, n0: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, cor := Color.WHITE) -> void:
	K.quad(m, P(a), P(bq), P(c), P(dq), (T.basis * n0).normalized(), ua, ub, uc, ud, cor)

## quadrilátero local com a textura medida no próprio plano: eu = direção do u, ev = "para cima" da textura, o = origem
func _gplano(m: String, a: Vector3, bq: Vector3, c: Vector3, dq: Vector3, n0: Vector3, eu: Vector3, ev: Vector3, cor := Color.WHITE, o := Vector3.ZERO) -> void:
	var t: Vector2 = K.MAT[m].t
	var U := []
	for p: Vector3 in [a, bq, c, dq]:
		var q := p - o
		U.append(Vector2(q.dot(eu) / t.x, -q.dot(ev) / t.y))
	_gq(m, a, bq, c, dq, n0, U[0], U[1], U[2], U[3], cor)

## faixa horizontal colada por fora na face pf da parede (pingadeira, rodapé), de a0 a a1 menos os buracos [Vector2]
func _gfaixa(ax: int, pf: float, a0: float, a1: float, y0: float, y1: float, sai: float, fora: int, buracos: Array, m: String, cor: Color) -> void:
	var s := float(fora)
	var segs := [Vector2(a0, a1)]
	for hv: Vector2 in buracos:
		var nv := []
		for q: Vector2 in segs:
			if hv.y <= q.x or hv.x >= q.y:
				nv.append(q)
				continue
			if hv.x > q.x + 0.02:
				nv.append(Vector2(q.x, hv.x))
			if hv.y < q.y - 0.02:
				nv.append(Vector2(hv.y, q.y))
		segs = nv
	for q: Vector2 in segs:
		bx(_g6(m), _gpp(ax, pf, q.x, y0, 0.0), _gpp(ax, pf, q.y, y1, s * sai), false, cor)

## quadro de aço fino em volta do vidro (sem grade no meio), afastado "off" do plano da parede
func _gquadro(ax: int, pc: float, o0: float, o1: float, yb: float, yt: float, off: float) -> void:
	var cq := Color(0.24, 0.25, 0.26)
	var f := 0.06
	var d0 := off - 0.025
	var d1 := off + 0.025
	bx(_g6("metal_escuro"), _gpp(ax, pc, o0, yb, d0), _gpp(ax, pc, o0 + f, yt, d1), false, cq)
	bx(_g6("metal_escuro"), _gpp(ax, pc, o1 - f, yb, d0), _gpp(ax, pc, o1, yt, d1), false, cq)
	bx(_g6("metal_escuro"), _gpp(ax, pc, o0 + f, yb, d0), _gpp(ax, pc, o1 - f, yb + f, d1), false, cq)
	bx(_g6("metal_escuro"), _gpp(ax, pc, o0 + f, yt - f, d0), _gpp(ax, pc, o1 - f, yt, d1), false, cq)

## janela de galpão no vão ("vao") da parede: vidro, quadro de aço, pingadeira e rufo por fora
func _gjanela(ax: int, pc: float, o0: float, o1: float, yb: float, yt: float, esp: float, fora: int, cr: Color) -> void:
	var s := float(fora)
	K.vidro(P(_gpp(ax, pc, o0, yb)), P(_gpp(ax, pc, o1, yb)), P(_gpp(ax, pc, o1, yt)), P(_gpp(ax, pc, o0, yt)), 1)
	conta.vidros += 1
	var n0 := Vector3(0, 0, s) if ax == 0 else Vector3(s, 0, 0)
	_gquadro(ax, pc, o0, o1, yb, yt, s * 0.03)
	var h := esp * 0.5
	bx(_g6("tinta"), _gpp(ax, pc, o0 - 0.06, yb - 0.05, s * (h - 0.01)), _gpp(ax, pc, o1 + 0.06, yb, s * (h + 0.08)), false, cr)
	bx(_g6("tinta"), _gpp(ax, pc, o0 - 0.06, yt, s * (h - 0.01)), _gpp(ax, pc, o1 + 0.06, yt + 0.06, s * (h + 0.05)), false, cr)

## telhado de duas águas do galpão, cumeeira de frente para trás (oitões na frente e nos fundos): chapa com as ondas
## descendo a água, forro aparente (a chapa por baixo), cumeeira, rufos, calhas e condutores; oitões com o material da
## parede. Devolve a altura da cumeeira.
func telhado_duas_galpao(H: float, m: String, ov: float, ang: float, ct := Color(0.74, 0.76, 0.77), cr := Color(0.3, 0.32, 0.34), m_par := "chapa", c_par := Color.WHITE, oz := 0.35, esp := 0.2) -> float:
	var t := tan(deg_to_rad(ang))
	var yr := H + hw * t
	var ye := H - ov * t
	var es := 0.07
	var z0 := -hd - oz
	var z1 := hd + oz
	for s: float in [-1.0, 1.0]:
		var xe := s * (hw + ov)
		var A := Vector3(0.0, yr, z0)
		var B := Vector3(0.0, yr, z1)
		var C := Vector3(xe, ye, z1)
		var D := Vector3(xe, ye, z0)
		var nl := Vector3(s * t, 1.0, 0.0).normalized()
		var ev := (A - D).normalized()
		_gplano(m, A, B, C, D, nl, Vector3(0, 0, 1), ev, ct, D)
		var dn := -nl * es
		_gplano(m, A + dn, B + dn, C + dn, D + dn, -nl, Vector3(0, 0, 1), ev, ct * Color(0.62, 0.62, 0.62), D)
		K.col_quad(P(A), P(B), P(C), P(D))
		# beirada da frente/fundos (rufo) e cumeeira dobrada
		for zz: float in [z0, z1]:
			K.viga("tinta", P(Vector3(0.0, yr + 0.01, zz)), P(Vector3(xe, ye + 0.01, zz)), 0.1, 0.16, cr)
		var cw := 0.34
		_gplano("tinta", Vector3(0.0, yr + 0.05, z0 - 0.02), Vector3(0.0, yr + 0.05, z1 + 0.02), Vector3(s * cw, yr + 0.05 - cw * t, z1 + 0.02), Vector3(s * cw, yr + 0.05 - cw * t, z0 - 0.02), nl, Vector3(0, 0, 1), ev, cr)
		# calha e dois condutores descendo pela parede
		var xc := s * (hw + ov + 0.05)
		bx(_g6("tinta"), Vector3(xc - 0.1, ye - 0.22, z0), Vector3(xc + 0.1, ye - 0.04, z1), false, cr)
		for zz: float in [-hd + 0.4, hd - 0.4]:
			var xw := s * (hw + 0.08)
			K.tubo("tinta", P(Vector3(xc, ye - 0.2, zz)), P(Vector3(xw, ye - 0.7, zz)), 0.055, 6, cr, false)
			K.tubo("tinta", P(Vector3(xw, ye - 0.7, zz)), P(Vector3(xw, gy + 0.12, zz)), 0.055, 6, cr, false)
	# oitões (triângulos em cima das paredes da frente e dos fundos), por fora e por dentro
	for s: float in [-1.0, 1.0]:
		var zo := s * hd
		var zi := s * (hd - esp)
		var nw := (T.basis * Vector3(0, 0, s)).normalized()
		K.tri_w(m_par, P(Vector3(-hw, H, zo)), P(Vector3(hw, H, zo)), P(Vector3(0.0, yr, zo)), nw, c_par)
		K.tri_w(m_par, P(Vector3(-hw, H, zi)), P(Vector3(hw, H, zi)), P(Vector3(0.0, yr, zi)), -nw, Color(0.92, 0.92, 0.9))
		K.col_tri(P(Vector3(-hw, H, zo)), P(Vector3(hw, H, zo)), P(Vector3(0.0, yr, zo)))
	return yr

## pórticos de aço por dentro (pilares, vigas inclinadas até a cumeeira, mãos-francesas) e terças embaixo da telha
func _gporticos(H: float, yr: float, ang: float, zfs: Array, e: float, ce: Color) -> void:
	var t := tan(deg_to_rad(ang))
	K.alvo = "inte"
	for zz: float in zfs:
		for s: float in [-1.0, 1.0]:
			var xc := s * (hw - e - 0.13)
			bx(_g6("tinta"), Vector3(xc - 0.11, 0.0, zz - 0.16), Vector3(xc + 0.11, H - 0.12, zz + 0.16), true, ce)
			K.viga("tinta", P(Vector3(xc, H - 0.3, zz)), P(Vector3(0.0, yr - 0.34, zz)), 0.14, 0.34, ce)
			var xm := s * (hw - e - 1.6)
			K.viga("tinta", P(Vector3(xc, H - 1.3, zz)), P(Vector3(xm, yr - 0.4 - absf(xm) * t, zz)), 0.07, 0.09, ce)
	# terças (perfis ao longo do galpão) e vigas do beiral
	var cl := ce.lerp(Color(0.8, 0.8, 0.8), 0.5)
	for s: float in [-1.0, 1.0]:
		for f: float in [0.12, 0.42, 0.72]:
			var x := s * hw * f
			var y := yr - absf(x) * t - 0.17
			K.viga("tinta", P(Vector3(x, y, -hd + e)), P(Vector3(x, y, hd - e)), 0.07, 0.16, cl)
		var xb := s * (hw - e - 0.13)
		K.viga("tinta", P(Vector3(xb, H - 0.2, -hd + e)), P(Vector3(xb, H - 0.2, hd - e)), 0.1, 0.2, cl)
	K.alvo = "pred"

## exaustor eólico (bola de aletas) em cima da cumeeira
func _gexaustor(p: Vector3) -> void:
	var perf := [Vector2(0.2, 0.0), Vector2(0.38, 0.36), Vector2(0.3, 0.64), Vector2(0.05, 0.78)]
	K.torno("chapa", P(p), perf, 8, Color(0.84, 0.85, 0.86))
	bx(_g6("tinta"), p + Vector3(-0.3, -0.06, -0.3), p + Vector3(0.3, 0.04, 0.3), false, Color(0.6, 0.62, 0.63))

## lanternim (ventilação) em cima da cumeeira, de z0 a z1: venezianas dos lados e telhadinho
func _glanternim(yr: float, t: float, z0: float, z1: float, ct: Color, cr: Color) -> void:
	var lw := 0.95
	var hv := 0.6
	var yb := yr - lw * t
	var tt := t * 1.4
	var ycap := yr + hv
	var cv := Color(0.72, 0.74, 0.75)
	for s: float in [-1.0, 1.0]:
		var x := s * lw
		_gplano("portao", Vector3(x, yb, z0), Vector3(x, yb, z1), Vector3(x, ycap, z1), Vector3(x, ycap, z0), Vector3(s, 0, 0), Vector3(0, 0, 1), Vector3.UP, cv)
		var A := Vector3(0.0, ycap + (lw + 0.3) * tt, z0 - 0.25)
		var B := Vector3(0.0, ycap + (lw + 0.3) * tt, z1 + 0.25)
		var C := Vector3(s * (lw + 0.3), ycap, z1 + 0.25)
		var D := Vector3(s * (lw + 0.3), ycap, z0 - 0.25)
		_gplano("chapa", A, B, C, D, Vector3(s * tt, 1.0, 0.0).normalized(), Vector3(0, 0, 1), (A - D).normalized(), ct, D)
		_gplano("tinta", A, B, C, D, -Vector3(s * tt, 1.0, 0.0).normalized(), Vector3(0, 0, 1), (A - D).normalized(), ct * Color(0.5, 0.5, 0.5), D)
	for zz: float in [z0, z1]:
		var sg := 1.0 if zz > 0.0 else -1.0
		var nz := Vector3(0, 0, sg)
		_gplano("tinta", Vector3(-lw, yb, zz), Vector3(lw, yb, zz), Vector3(lw, ycap, zz), Vector3(-lw, ycap, zz), nz, Vector3(1, 0, 0), Vector3.UP, cr)
		K.tri_w("tinta", P(Vector3(-lw - 0.3, ycap, zz + sg * 0.25)), P(Vector3(lw + 0.3, ycap, zz + sg * 0.25)), P(Vector3(0.0, ycap + (lw + 0.3) * tt, zz + sg * 0.25)), (T.basis * nz).normalized(), cr)

## rampa de concreto do piso até o chão: de x0 a x1, começando em z0 (alto, y0) e descendo comp até y1
func _grampa(x0: float, x1: float, z0: float, comp: float, y0: float, y1: float) -> void:
	var a := Vector3(x0, y0, z0)
	var bq := Vector3(x1, y0, z0)
	var c := Vector3(x1, y1, z0 + comp)
	var dq := Vector3(x0, y1, z0 + comp)
	var nl := Vector3(0, comp, y0 - y1).normalized()
	K.face_n("concreto", P(a), P(bq), P(c), P(dq), (T.basis * nl).normalized(), Color(0.84, 0.82, 0.78))
	for x: float in [x0, x1]:
		var sx := 1.0 if x == x1 else -1.0
		K.tri_w("concreto", P(Vector3(x, y0, z0)), P(Vector3(x, y1 - 0.3, z0)), P(Vector3(x, y1, z0 + comp)), (T.basis * Vector3(sx, 0, 0)).normalized(), Color(0.8, 0.78, 0.74))
	K.col_quad(P(a), P(bq), P(c), P(dq))

## portão de correr (fora da parede z = zf): trilho em cima, duas folhas de chapa com quadro estacionadas dos lados do
## vão (às vezes uma meio fechada); x = travessas em X (celeiro). As folhas batem.
func _gportao_correr(gc: float, pg: float, gh: float, zf: float, cor: Color, cq: Color, m := "chapa", x := false) -> void:
	var lw := pg * 0.5 + 0.1
	var z0 := zf + 0.1
	var z1 := zf + 0.17
	var yt := gh + 0.12
	bx(_g6("tinta"), Vector3(gc - pg - 0.4, yt, zf), Vector3(gc + pg + 0.4, yt + 0.2, zf + 0.24), false, cq)
	for sg: float in [-1.0, 1.0]:
		var fecha := 0.0
		if rng.randf() < 0.35:
			fecha = rng.randf_range(0.15, 0.5)
		var xin := gc + sg * (pg * 0.5 - 0.08 - fecha * lw)
		var xout := xin + sg * lw
		var xa := minf(xin, xout)
		var xb := maxf(xin, xout)
		bx(_g6(m), Vector3(xa, 0.04, z0), Vector3(xb, yt, z1), true, cor)
		var q := 0.08
		var zq := z1 + 0.03
		bx(_g6("tinta"), Vector3(xa, 0.04, z1), Vector3(xb, 0.04 + q, zq), false, cq)
		bx(_g6("tinta"), Vector3(xa, yt - q, z1), Vector3(xb, yt, zq), false, cq)
		if x:
			K.viga("tinta", P(Vector3(xa + q, 0.04 + q, zq - 0.01)), P(Vector3(xb - q, yt - q, zq - 0.01)), 0.1, 0.03, cq)
			K.viga("tinta", P(Vector3(xb - q, 0.04 + q, zq - 0.01)), P(Vector3(xa + q, yt - q, zq - 0.01)), 0.1, 0.03, cq)
		else:
			bx(_g6("tinta"), Vector3(xa, yt * 0.5 - q * 0.5, z1), Vector3(xb, yt * 0.5 + q * 0.5, zq), false, cq)
		# roldanas no trilho e puxador
		for xr: float in [xa + 0.3, xb - 0.3]:
			bx(_g6("metal_escuro"), Vector3(xr - 0.06, yt - 0.02, zf + 0.12), Vector3(xr + 0.06, yt + 0.12, zf + 0.2), false)
		var xp := xin - sg * 0.28
		bx(_g6("metal_escuro"), Vector3(xp - 0.025, 0.95, zq), Vector3(xp + 0.025, 1.45, zq + 0.06), false)

## porta de enrolar de aço no vão da frente (z = zf): cortina meio abaixada, caixa do rolo e guias
func _gporta_enrolar(gc: float, gw: float, gh: float, zf: float, cr: Color) -> void:
	var desce := rng.randf_range(0.5, 1.3)
	var z := zf + 0.06
	var x0 := gc - gw * 0.5
	var x1 := gc + gw * 0.5
	var y0 := gh - desce
	var cc := Color(0.86, 0.87, 0.88) if rng.randf() < 0.6 else cr.lerp(Color(0.9, 0.9, 0.9), 0.35)
	_gplano("portao", Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, gh, z), Vector3(x0, gh, z), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3.UP, cc)
	_gplano("portao", Vector3(x0, y0, z - 0.03), Vector3(x1, y0, z - 0.03), Vector3(x1, gh, z - 0.03), Vector3(x0, gh, z - 0.03), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3.UP, cc * Color(0.8, 0.8, 0.8))
	bx(_g6("tinta"), Vector3(x0, y0 - 0.07, z - 0.05), Vector3(x1, y0, z + 0.03), false, Color(0.36, 0.37, 0.38))
	_col(Vector3(x0, y0 - 0.07, z - 0.05), Vector3(x1, gh, z + 0.03))
	bx(_g6("tinta"), Vector3(x0 - 0.14, gh, zf), Vector3(x1 + 0.14, gh + 0.46, zf + 0.44), false, cr)
	for xg: float in [x0 - 0.05, x1 + 0.05]:
		bx(_g6("tinta"), Vector3(xg - 0.06, 0.0, zf), Vector3(xg + 0.06, gh, zf + 0.12), false, Color(0.5, 0.51, 0.52))

## placa: faixa i (de 8) do atlas na fachada, centro (x, y), largura lg, altura h, encostada no plano z = zf (+z)
func _gplaca(i: int, x: float, y: float, lg: float, h: float, zf: float, atlas := "letreiros") -> void:
	var uv := Rect2(0, i / 8.0 + 0.004, 1, 1.0 / 8.0 - 0.008)
	bx(["metal_escuro", "metal_escuro", atlas, "metal_escuro", "metal_escuro", "metal_escuro"], Vector3(x - lg * 0.5, y - h * 0.5, zf), Vector3(x + lg * 0.5, y + h * 0.5, zf + 0.06), false, Color.WHITE, {"uvr": uv})

## plaquinha do atlas "detalhes" (região r) encostada na parede: c = centro na face da parede, f = 0..3 (+x, -x, +z, -z)
func _gaviso(r: Rect2, c: Vector3, lg: float, h: float, f: int) -> void:
	var nv: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][f]
	var tv := Vector3(absf(nv.z), 0, absf(nv.x))
	var mats := _g6("metal_escuro")
	mats[f] = "detalhes"
	var a := c - tv * lg * 0.5 - Vector3(0, h * 0.5, 0)
	var z := c + tv * lg * 0.5 + Vector3(0, h * 0.5, 0) + nv * 0.04
	bx(mats, a, z, false, Color.WHITE, {"uvr": r})

## luminária de parede (pétala) virada para +z na parede z = zf
func _gluminaria(x: float, y: float, zf: float) -> void:
	bx(_g6("metal_escuro"), Vector3(x - 0.05, y - 0.05, zf), Vector3(x + 0.05, y + 0.05, zf + 0.3), false)
	bx(_g6("metal_escuro"), Vector3(x - 0.17, y - 0.02, zf + 0.22), Vector3(x + 0.17, y + 0.06, zf + 0.5), false)
	bx(_g6("pintura"), Vector3(x - 0.14, y - 0.06, zf + 0.25), Vector3(x + 0.14, y - 0.02, zf + 0.47), false, Color(1.0, 0.98, 0.9))

## tambor de 200 litros (cor com dois frisos); colide
func _gtambor(c: Vector3, cor: Color) -> void:
	K.cilindro("tinta", P(c), 0.29, 0.88, 8, cor, true)
	_col(c + Vector3(-0.29, 0, -0.29), c + Vector3(0.29, 0.88, 0.29))

## palete com carga (caixas de papelão do atlas "carga"); carga 0 = vazio, 1 e 2 = variantes; colide
func _gpalete(c: Vector3, ang: float, carga: int, alt := 1.0) -> void:
	bx_rot(["madeira_escura", "madeira_escura", "madeira_escura", "madeira_escura", "piso_madeira", "madeira_escura"], c + Vector3(0, 0.07, 0), Vector3(1.2, 0.14, 1.0), ang, true, Color(0.95, 0.86, 0.72))
	if carga == 0:
		return
	var uv: Rect2 = RG_PALETE[(carga - 1) % 2]
	var xf := T * Transform3D(Basis(Vector3.UP, ang), c + Vector3(0, 0.14 + alt * 0.5, 0))
	K.caixa("carga", xf, Vector3(1.14, alt, 0.94), Color.WHITE, {"uvr": uv})
	K.col(xf, Vector3(1.14, alt, 0.94))

## caixote de madeira (atlas "carga"); colide
func _gcaixote(c: Vector3, ang: float, s: Vector3, v := 0) -> void:
	var uv: Rect2 = RG_CAIXOTE[v % 2] if v < 2 else RG_CAIXA[(v - 2) % 4]
	var xf := T * Transform3D(Basis(Vector3.UP, ang), c + Vector3(0, s.y * 0.5, 0))
	K.caixa("carga", xf, s, Color.WHITE, {"uvr": uv})
	K.col(xf, s)

## estante porta-palete (montantes azuis, longarinas laranja, carga em 2 níveis); c = centro no chão, ao longo do eixo x local girado
func _gestante(c: Vector3, ang: float, lg: float, alt: float) -> void:
	var cu := Color(0.18, 0.34, 0.62)
	var cv := Color(0.92, 0.48, 0.1)
	var B := Basis(Vector3.UP, ang)
	var nm := int(ceil(lg / 2.7)) + 1
	for i in nm:
		var x := lerpf(-lg * 0.5, lg * 0.5, float(i) / (nm - 1))
		for zz: float in [-0.48, 0.48]:
			K.caixa("tinta", T * Transform3D(B, c + B * Vector3(x, alt * 0.5, zz)), Vector3(0.09, alt, 0.09), cu)
	var nv := 0
	for yy: float in [0.15, 1.75, 3.35]:
		if yy > alt - 0.6:
			continue
		if yy > 0.5:
			for zz: float in [-0.48, 0.48]:
				K.caixa("tinta", T * Transform3D(B, c + B * Vector3(0, yy - 0.07, zz)), Vector3(lg, 0.13, 0.06), cv)
		for i in nm - 1:
			if rng.randf() < 0.25:
				continue
			var x := lerpf(-lg * 0.5, lg * 0.5, (float(i) + 0.5) / (nm - 1))
			var bw := lg / (nm - 1) - 0.25
			var h := rng.randf_range(0.8, 1.25)
			K.caixa("carga", T * Transform3D(B, c + B * Vector3(x, yy + h * 0.5, 0)), Vector3(bw, h, 0.92), Color.WHITE, {"uvr": RG_PALETE[nv % 2]})
			nv += 1
	K.col(T * Transform3D(B, c + Vector3(0, alt * 0.5, 0)), Vector3(lg, alt, 1.06))

## carga e máquinas dentro do galpão, encostadas nas paredes (registra em ocup para o loot não cair dentro)
func _gcarga(tp: String, H: float, e: float) -> void:
	var x0 := -hw + e + 0.5
	var x1 := hw - e - 0.5
	var z0 := -hd + e + 0.5
	var z1 := hd - e - 0.5
	K.alvo = "inte"
	var lista := []      # [tipo, largura, fundo]
	match tp:
		"armazem":
			lista = [["estante", minf(w * 0.5, 11.0), 1.1], ["estante", minf(w * 0.35, 8.2), 1.1], ["palete", 1.3, 1.1], ["palete", 1.3, 1.1],
				["palete", 1.3, 1.1], ["palete", 1.3, 1.1], ["tambores", 1.3, 0.7], ["caixotes", 1.4, 1.1]]
		"oficina":
			lista = [["bancada", 3.0, 0.8], ["elevador", 3.4, 1.2], ["pneus", 0.8, 0.8], ["pneus", 0.8, 0.8], ["tambores", 1.3, 0.7],
				["compressor", 1.5, 0.6], ["caixotes", 1.4, 1.1]]
		"usina":
			lista = [["gerador", 3.2, 1.6], ["gerador", 3.2, 1.6], ["quadro", 2.4, 0.6], ["tambores", 1.3, 0.7], ["palete", 1.3, 1.1],
				["caixotes", 1.4, 1.1], ["palete", 1.3, 1.1]]
		_:
			lista = [["palete", 1.3, 1.1], ["palete", 1.3, 1.1], ["palete", 1.3, 1.1], ["tambores", 1.3, 0.7], ["caixotes", 1.4, 1.1],
				["estante", minf(w * 0.4, 6.0), 1.1]]
	for it: Array in lista:
		var tpi: String = it[0]
		var lw: float = it[1]
		var fd: float = it[2]
		for tent in 24:
			var lado := rng.randi() % 4 if tent < 20 else 0
			var cx := 0.0
			var cz := 0.0
			var ang := 0.0
			var gw := lw
			var gd := fd
			match lado:
				0:
					cx = rng.randf_range(x0 + lw * 0.5, x1 - lw * 0.5)
					cz = z0 + fd * 0.5
				1:
					cx = x0 + fd * 0.5
					cz = rng.randf_range(z0 + lw * 0.5, z1 - lw * 0.5)
					ang = PI * 0.5
					gw = fd
					gd = lw
				2:
					cx = x1 - fd * 0.5
					cz = rng.randf_range(z0 + lw * 0.5, z1 - lw * 0.5)
					ang = -PI * 0.5
					gw = fd
					gd = lw
				3:
					cx = rng.randf_range(x0 + lw * 0.5 + 1.0, x1 - lw * 0.5 - 1.0)
					cz = rng.randf_range(z0 + fd * 0.5 + 1.0, z1 - fd * 0.5 - 3.5)
					ang = rng.randf_range(-0.3, 0.3)
			if tpi in ["estante", "elevador", "gerador", "quadro", "bancada"] and lado == 3:
				continue
			var rr := Rect2(cx - gw * 0.5, cz - gd * 0.5, gw, gd)
			if rr.position.x < x0 - 0.3 or rr.end.x > x1 + 0.3 or rr.position.y < z0 - 0.3 or rr.end.y > z1 + 0.3:
				continue
			if not _livre(0, rr.grow(0.3)):
				continue
			ocup.append([0, rr.grow(0.35)])
			_gpeca(tpi, Vector3(cx, 0.0, cz), ang, lw, fd, H)
			break
	K.alvo = "pred"

func _gpeca(tpi: String, c: Vector3, ang: float, lw: float, fd: float, H: float) -> void:
	var B := Basis(Vector3.UP, ang)
	match tpi:
		"palete":
			_gpalete(c, ang + rng.randf_range(-0.08, 0.08), 1 + rng.randi() % 2, rng.randf_range(0.7, 1.4))
		"estante":
			_gestante(c, ang, lw, minf(4.6, H - 0.6))
		"tambores":
			for k in 2 + rng.randi() % 2:
				var o := B * Vector3(-0.32 + k * 0.62, 0, rng.randf_range(-0.05, 0.05))
				_gtambor(c + Vector3(o.x, 0, o.z), GP_TAMBOR[rng.randi() % GP_TAMBOR.size()])
		"caixotes":
			_gcaixote(c, ang + rng.randf_range(-0.1, 0.1), Vector3(1.1, 0.9, 0.9), 0)
			if rng.randf() < 0.6:
				_gcaixote(c + Vector3(0, 0.9, 0), ang + rng.randf_range(-0.2, 0.2), Vector3(0.8, 0.7, 0.7), 1)
		"pneus":
			for k in 3 + rng.randi() % 3:
				K.tubo("borracha", P(c + Vector3(0, 0.02 + k * 0.23, 0)), P(c + Vector3(0, 0.22 + k * 0.23, 0)), 0.34, 8, Color.WHITE, true)
			_col(c + Vector3(-0.34, 0, -0.34), c + Vector3(0.34, 1.0, 0.34))
		"bancada":
			K.caixa(["madeira", "madeira", "madeira", "madeira", "piso_madeira", "madeira"], T * Transform3D(B, c + B * Vector3(0, 0.89, 0)), Vector3(lw, 0.06, fd), Color(0.78, 0.66, 0.5))
			K.caixa("tinta", T * Transform3D(B, c + B * Vector3(-lw * 0.3, 0.43, 0)), Vector3(lw * 0.34, 0.86, fd - 0.08), Color(0.62, 0.18, 0.14))
			K.caixa("tinta", T * Transform3D(B, c + B * Vector3(lw * 0.42, 0.43, 0)), Vector3(0.08, 0.86, fd - 0.1), Color(0.3, 0.3, 0.32))
			K.caixa("tinta", T * Transform3D(B, c + B * Vector3(0, 1.6, -fd * 0.5 + 0.03)), Vector3(lw - 0.2, 1.0, 0.04), Color(0.86, 0.84, 0.78))
			K.col(T * Transform3D(B, c + B * Vector3(0, 0.46, 0)), Vector3(lw, 0.92, fd))
		"elevador":
			var cc := Color(0.2, 0.34, 0.62)
			for s: float in [-1.0, 1.0]:
				K.caixa("tinta", T * Transform3D(B, c + B * Vector3(s * lw * 0.5, 1.6, 0)), Vector3(0.32, 3.2, 0.42), cc)
				K.col(T * Transform3D(B, c + B * Vector3(s * lw * 0.5, 1.6, 0)), Vector3(0.32, 3.2, 0.42))
				K.caixa("tinta", T * Transform3D(B, c + B * Vector3(s * lw * 0.3, 0.55, 0)), Vector3(lw * 0.35, 0.08, 0.16), Color(0.3, 0.3, 0.32))
			K.caixa("tinta", T * Transform3D(B, c + B * Vector3(0, 3.25, 0)), Vector3(lw + 0.3, 0.14, 0.2), cc)
		"compressor":
			K.tubo("tinta", P(c + B * Vector3(-lw * 0.5 + 0.1, 0.42, 0)), P(c + B * Vector3(lw * 0.5 - 0.1, 0.42, 0)), 0.3, 9, Color(0.72, 0.16, 0.12), true)
			K.caixa("tinta", T * Transform3D(B, c + B * Vector3(0.1, 0.9, 0)), Vector3(0.6, 0.34, 0.4), Color(0.25, 0.26, 0.27))
			K.col(T * Transform3D(B, c + B * Vector3(0, 0.55, 0)), Vector3(lw, 1.1, fd))
		"gerador":
			var cg := Color(0.3, 0.46, 0.34) if rng.randf() < 0.5 else Color(0.82, 0.62, 0.16)
			K.caixa("tinta", T * Transform3D(B, c + B * Vector3(0, 0.12, 0)), Vector3(lw + 0.2, 0.24, fd + 0.2), Color(0.32, 0.32, 0.33))
			K.caixa("tinta", T * Transform3D(B, c + B * Vector3(-lw * 0.2, 0.94, 0)), Vector3(lw * 0.6, 1.4, fd), cg)
			K.tubo("tinta", P(c + B * Vector3(lw * 0.1, 0.9, 0)), P(c + B * Vector3(lw * 0.5, 0.9, 0)), fd * 0.42, 10, cg * Color(0.85, 0.85, 0.85), true)
			K.tubo("tinta", P(c + B * Vector3(-lw * 0.3, 1.64, 0)), P(c + B * Vector3(-lw * 0.3, H - 0.4, 0)), 0.12, 6, Color(0.36, 0.36, 0.37), false)
			K.col(T * Transform3D(B, c + B * Vector3(0, 0.85, 0)), Vector3(lw + 0.2, 1.7, fd + 0.2))
		"quadro":
			for k in 3:
				K.caixa("tinta", T * Transform3D(B, c + B * Vector3(-lw * 0.33 + k * lw * 0.33, 1.0, 0)), Vector3(lw * 0.31, 2.0, fd), Color(0.6, 0.63, 0.62))
			K.col(T * Transform3D(B, c + B * Vector3(0, 1.0, 0)), Vector3(lw, 2.0, fd))

func galpao(tp: String) -> void:
	if tp == "celeiro":
		_celeiro()
		return
	var H := float(b.get("alto", 5.0 if tp != "armazem" else 6.5))
	if tp == "oficina":
		H = 5.2
	var e := 0.2            # parede (mureta + chapa)
	var hm := 0.9           # mureta de concreto/bloco embaixo da chapa
	var pal: Array = GP_PALETAS[rng.randi() % GP_PALETAS.size()]
	if b.has("seed_cor"):          # gêmeo do outro lado do mapa: mesma geometria, outra paleta
		var ng := GP_PALETAS.size()
		pal = GP_PALETAS[(GP_PALETAS.find(pal) + 1 + int(b.seed_cor) % (ng - 1)) % ng]
	var cp: Color = pal[0]
	var cr: Color = pal[1]
	var cg: Color = pal[2]
	var ce: Color = pal[3]
	var ct: Color = Color(0.72, 0.74, 0.75) if rng.randf() < 0.55 else cr.lerp(Color(0.85, 0.85, 0.85), 0.3)
	var cm := Color(0.84, 0.82, 0.78)
	var mm := "concreto" if rng.randf() < 0.5 else "bloco"
	var ang := 10.0 if w < 20.0 else 8.0
	_base(Rect2(-hw, -hd, w, d))
	# ---- vãos: portão(ões) na frente, porta de gente na lateral (e às vezes nos fundos), janelas altas entre os pórticos
	var ofi := tp == "oficina"
	var portoes := []       # [centro x, largura, altura, "correr" | "enrolar"]
	var xpo := 0.0          # porta de gente da oficina (na frente)
	if ofi and w >= 13.0:
		for sx: float in [-1.0, 1.0]:
			portoes.append([sx * w * 0.22, 3.4, 3.8, "enrolar"])
	elif ofi:
		portoes.append([-w * 0.14, 3.4, 3.8, "enrolar"])
		xpo = w * 0.3
	else:
		var pg := clampf(w * 0.38, 3.6, 6.0)
		var gh := minf(4.6, H - 0.8)
		if tp == "usina":
			pg = minf(7.0, w * 0.3)
			gh = minf(6.0, H - 2.5)
		portoes.append([0.0, pg, gh, "correr"])
	var fr_b := []
	var fr_c := []
	var bur_f := []
	for g: Array in portoes:
		var gc: float = g[0]
		var gw: float = g[1]
		var ghh: float = g[2]
		fr_b.append({"c": gc, "w": gw, "b": 0.0, "t": hm + 0.1, "tipo": "vao"})
		fr_c.append({"c": gc, "w": gw, "b": -hm, "t": ghh - hm, "tipo": "vao"})
		bur_f.append(Vector2(gc - gw * 0.5, gc + gw * 0.5))
		ocup.append([0, Rect2(gc - gw * 0.5 - 0.6, hd - 4.5, gw + 1.2, 4.5)])
	if ofi:
		fr_b.append({"c": xpo, "w": PW, "b": 0.0, "t": hm + 0.1, "tipo": "vao"})
		fr_c.append({"c": xpo, "w": PW, "b": -hm, "t": PH - hm, "tipo": "porta", "sem_degrau": xpo == 0.0})
		bur_f.append(Vector2(xpo - PW * 0.5 - 0.1, xpo + PW * 0.5 + 0.1))
		ocup.append([0, Rect2(xpo - 1.0, hd - 2.2, 2.0, 2.2)])
	# pórticos (vãos de ~6 m): a porta do lado fica no meio de um vão, as janelas altas nos outros
	var nf := maxi(2, int(ceil(d / 6.0)) + 1)
	var zfs := []
	for i in nf:
		zfs.append(lerpf(-hd + e + 0.3, hd - e - 0.3, float(i) / (nf - 1)))
		for sx: float in [-1.0, 1.0]:
			ocup.append([0, Rect2(sx * (hw - e - 0.13) - 0.25, float(zfs[i]) - 0.3, 0.5, 0.6)])
	var vp := rng.randi() % (nf - 1)
	var zl := (float(zfs[vp]) + float(zfs[vp + 1])) * 0.5
	var lf_b := [{"c": zl, "w": PW, "b": 0.0, "t": hm + 0.1, "tipo": "vao"}]
	var lf_c := [{"c": zl, "w": PW, "b": -hm, "t": PH - hm, "tipo": "porta"}]
	var bur_l := [Vector2(zl - PW * 0.5 - 0.12, zl + PW * 0.5 + 0.12)]
	ocup.append([0, Rect2(-hw, zl - 1.0, 2.2, 2.0)])
	var bk_b := []
	var bk_c := []
	var bur_b := []
	var tem_bk := rng.randf() < 0.5
	if b.has("fundos"):
		tem_bk = int(b.fundos) == 1
	if tem_bk:
		var xb := rng.randf_range(-hw + 1.8, hw - 1.8)
		bk_b.append({"c": xb, "w": PW, "b": 0.0, "t": hm + 0.1, "tipo": "vao"})
		bk_c.append({"c": xb, "w": PW, "b": -hm, "t": PH - hm, "tipo": "porta"})
		bur_b.append(Vector2(xb - PW * 0.5 - 0.12, xb + PW * 0.5 + 0.12))
		ocup.append([0, Rect2(xb - 1.0, -hd, 2.0, 2.2)])
	var rt_b := []
	var rt_c := []
	var jb := H - 1.75
	var jt := H - 0.55
	var janelas := []
	for s: float in [-1.0, 1.0]:
		for i in nf - 1:
			if s < 0.0 and i == vp:
				continue
			var za: float = float(zfs[i]) + 0.45
			var zb: float = float(zfs[i + 1]) - 0.45
			var jw := minf(2.6, zb - za)
			if jw < 1.2:
				continue
			var zc := (za + zb) * 0.5
			janelas.append([s, zc, jw])
			var v := {"c": zc, "w": jw, "b": jb - hm, "t": jt - hm, "tipo": "vao"}
			if s < 0.0:
				lf_c.append(v)
			else:
				rt_c.append(v)
	var jan_f := []         # [z da parede, fora, x0, x1]
	if w >= 18.0 and not ofi:
		var pgf: float = portoes[0][1]
		for sx: float in [-1.0, 1.0]:
			var a0 := pgf * 0.5 + 1.0
			var a1 := hw - 1.0
			var jw := minf(3.0, a1 - a0 - 1.0)
			if jw < 1.4:
				continue
			var xc := sx * (a0 + a1) * 0.5
			fr_c.append({"c": xc, "w": jw, "b": jb - hm, "t": jt - hm, "tipo": "vao"})
			jan_f.append([hd - e * 0.5, 1, xc - jw * 0.5, xc + jw * 0.5])
			var livre := true
			for q: Vector2 in bur_b:
				if q.y > xc - jw * 0.5 - 0.3 and q.x < xc + jw * 0.5 + 0.3:
					livre = false
			if livre:
				bk_c.append({"c": xc, "w": jw, "b": jb - hm, "t": jt - hm, "tipo": "vao"})
				jan_f.append([-hd + e * 0.5, -1, xc - jw * 0.5, xc + jw * 0.5])
	# ---- paredes: mureta embaixo, chapa trapezoidal em cima
	parede(0, hd - e * 0.5, -hw, hw, 0.0, hm, e, 1, fr_b, mm, mm, cm)
	parede(0, hd - e * 0.5, -hw, hw, hm, H, e, 1, fr_c, "chapa", "chapa", cp)
	parede(0, -hd + e * 0.5, -hw, hw, 0.0, hm, e, -1, bk_b, mm, mm, cm)
	parede(0, -hd + e * 0.5, -hw, hw, hm, H, e, -1, bk_c, "chapa", "chapa", cp)
	parede(1, -hw + e * 0.5, -hd + e, hd - e, 0.0, hm, e, -1, lf_b, mm, mm, cm)
	parede(1, -hw + e * 0.5, -hd + e, hd - e, hm, H, e, -1, lf_c, "chapa", "chapa", cp)
	parede(1, hw - e * 0.5, -hd + e, hd - e, 0.0, hm, e, 1, rt_b, mm, mm, cm)
	parede(1, hw - e * 0.5, -hd + e, hd - e, hm, H, e, 1, rt_c, "chapa", "chapa", cp)
	for jj: Array in jan_f:
		K.vidro(P(Vector3(jj[2], jb, jj[0])), P(Vector3(jj[3], jb, jj[0])), P(Vector3(jj[3], jt, jj[0])), P(Vector3(jj[2], jt, jj[0])), 1)
		conta.vidros += 1
		var sf := float(jj[1])
		var zq := float(jj[0]) + sf * 0.03
		_gquadro(0, float(jj[0]), float(jj[2]), float(jj[3]), jb, jt, zq - float(jj[0]))
		var zo := float(jj[0]) + sf * e * 0.5
		bx(_g6("tinta"), Vector3(float(jj[2]) - 0.06, jb - 0.05, zo - sf * 0.01), Vector3(float(jj[3]) + 0.06, jb, zo + sf * 0.08), false, cr)
		bx(_g6("tinta"), Vector3(float(jj[2]) - 0.06, jt, zo - sf * 0.01), Vector3(float(jj[3]) + 0.06, jt + 0.06, zo + sf * 0.05), false, cr)
	for jj: Array in janelas:
		var s: float = jj[0]
		var zc: float = jj[1]
		var jw: float = jj[2]
		_gjanela(1, s * (hw - e * 0.5), zc - jw * 0.5, zc + jw * 0.5, jb, jt, e, int(s), cr)
	# pingadeira em cima da mureta e cantoneiras
	_gfaixa(0, hd, -hw - 0.03, hw + 0.03, hm - 0.03, hm + 0.05, 0.05, 1, bur_f, "tinta", cr)
	_gfaixa(0, -hd, -hw - 0.03, hw + 0.03, hm - 0.03, hm + 0.05, 0.05, -1, bur_b, "tinta", cr)
	_gfaixa(1, -hw, -hd, hd, hm - 0.03, hm + 0.05, 0.05, -1, bur_l, "tinta", cr)
	_gfaixa(1, hw, -hd, hd, hm - 0.03, hm + 0.05, 0.05, 1, [], "tinta", cr)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			bx(_g6("tinta"), Vector3(sx * hw - 0.09, hm, sz * hd - 0.09), Vector3(sx * hw + 0.09, H, sz * hd + 0.09), false, cr)
	# ---- telhado, ventilação e estrutura
	var yr := telhado_duas_galpao(H, "chapa", 0.45, ang, ct, cr, "chapa", cp, 0.35, e)
	var t := tan(deg_to_rad(ang))
	if tp == "armazem" or tp == "usina":
		_glanternim(yr, t, -hd + 1.2, hd - 1.2, ct, cr)
	else:
		var ne := 2 if d < 12.0 else 3
		for i in ne:
			_gexaustor(Vector3(0.0, yr + 0.05, lerpf(-hd + 2.0, hd - 2.0, (i + 0.5) / ne)))
	_gporticos(H, yr, ang, zfs, e, ce)
	# ---- frente: calçada, rampa, portões, luminárias e placa
	bx(_g6("concreto"), Vector3(-hw - 0.3, gy - 1.6, hd), Vector3(hw + 0.3, 0.0, hd + 0.9), true, Color(0.84, 0.82, 0.78))
	var rx0 := INF
	var rx1 := -INF
	for g: Array in portoes:
		var gc: float = g[0]
		var gw: float = g[1]
		var ghh: float = g[2]
		rx0 = minf(rx0, gc - gw * 0.5 - 0.6)
		rx1 = maxf(rx1, gc + gw * 0.5 + 0.6)
		if String(g[3]) == "correr":
			_gportao_correr(gc, gw, ghh, hd, cg, cr)
		else:
			_gporta_enrolar(gc, gw, ghh, hd, cr)
		for sx: float in [-1.0, 1.0]:
			_gluminaria(gc + sx * (gw * 0.5 + 0.55), ghh + 0.55, hd)
		if tp == "usina":
			for sx: float in [-1.0, 1.0]:
				_gaviso(RD_TENSAO, Vector3(gc + sx * (gw + 0.9), 1.8, hd), 0.7, 0.7, 2)
	_grampa(rx0, rx1, hd + 0.9, 1.6, 0.0, gy)
	if ofi:
		_gplaca(0, 0.0, 4.78, 5.6, 0.7, hd)
	elif tp == "armazem" or rng.randf() < 0.4:
		_gplaca(5, 0.0, H + (yr - H) * 0.3, minf(4.0, w * 0.4), minf(4.0, w * 0.4) / 8.0, hd)
	if tp == "usina" or tp == "armazem":
		# venezianas de ventilação embaixo das janelas
		for jj: Array in janelas:
			var sv: float = jj[0]
			_gaviso(RD_GRELHA, Vector3(sv * hw, 2.2, float(jj[1])), 1.1, 1.1, 0 if sv > 0.0 else 1)
	# marquise da porta lateral
	var zq := zl
	bx(_g6("chapa"), Vector3(-hw - 0.9, PH + 0.35, zq - 0.9), Vector3(-hw, PH + 0.42, zq + 0.9), false, cr)
	# ---- usina: chaminé com faixas e duto
	if tp == "usina":
		# chaminé (sai do chão de dentro e fura o telhado) com faixas vermelhas
		var pc := Vector3(hw - 3.6, 0.0, 2.0)
		var hc := yr + 8.0
		K.cilindro("concreto", P(pc), 0.85, hc, 10, Color(0.8, 0.78, 0.74), false, 0.62)
		for k in 2:
			K.cilindro("tinta", P(pc + Vector3(0, hc - 1.6 - k * 1.6, 0)), 0.66 + k * 0.04, 0.8, 10, Color(0.75, 0.16, 0.12), false)
		K.cilindro("tinta", P(pc + Vector3(0, hc, 0)), 0.68, 0.25, 10, Color(0.2, 0.2, 0.2), true, 0.5)
		_col(pc + Vector3(-0.8, 0, -0.8), pc + Vector3(0.8, hc, 0.8))
		ocup.append([0, Rect2(pc.x - 1.2, pc.z - 1.2, 2.4, 2.4)])
	# ---- mezanino (armazém, usina): plataforma nos fundos com escada
	if tp in ["armazem", "usina"] and d > 12.0 and w > 12.0:
		var zm0 := -hd + e
		var zm1 := -hd + e + minf(5.0, d * 0.35)
		var ym := 3.2
		laje(Rect2(-hw + e, zm0, w - 2 * e, zm1 - zm0), ym, 0.2, [], "concreto", "metal_escuro")
		corrimao(Vector3(-hw + e, ym, zm1), Vector3(hw - e - 1.4, ym, zm1))
		var xa := hw - e - 1.25
		escada(1, zm1 + ESC_L, zm1, xa, xa + 1.2, 0.0, ym, "metal", Color(0.5, 0.52, 0.5))
		ocup.append([0, Rect2(xa - 0.3, zm1, 1.6, ESC_L + 1.0)])
		ocup.append([0, Rect2(-hw, zm0, w, zm1 - zm0 + 0.2)])
		K.alvo = "inte"
		for i in 3:
			var xm := lerpf(-hw + 2.0, hw - 3.5, i / 2.0)
			if i != 1:
				_gpalete(Vector3(xm + 1.2, ym, zm0 + 1.0), rng.randf_range(-0.1, 0.1), 1 + i % 2, rng.randf_range(0.7, 1.1))
			_loot(Vector3(xm, ym, (zm0 + zm1) * 0.5))
		K.alvo = "pred"
		if tp == "usina" and H > 9.0:
			var ym2 := 6.4
			laje(Rect2(-hw + e, zm0, 4.0, zm1 - zm0), ym2, 0.2, [], "concreto", "metal_escuro")
			escada(0, -hw + e + 4.0 + ESC_L, -hw + e + 4.0, zm1 - 1.2, zm1, ym, ym2, "metal", Color(0.5, 0.52, 0.5))
			corrimao(Vector3(-hw + e, ym2, zm1), Vector3(-hw + e + 4.0, ym2, zm1))
			_loot(Vector3(-hw + 2.0, ym2, (zm0 + zm1) * 0.5))
	# ---- carga, máquinas e loot
	_gcarga(tp, H, e)
	quartos.append([0, Rect2(-hw + e, -hd + e, w - 2 * e, d - 2 * e), "deposito"])
	_mobilia()

## celeiro: tábuas vermelhas com acabamentos brancos, telhado holandês (duas inclinações de cada lado) de zinco,
## portão de correr com X, porta do palheiro no oitão com o beiral do guincho, palheiro (mezanino) com fardos
func _celeiro() -> void:
	var H := 4.6
	var e := 0.2
	var hm := 0.5
	var cw := Color(0.66, 0.2, 0.16) if rng.randf() < 0.75 else Color(0.8, 0.72, 0.6)
	var cb := Color(0.95, 0.93, 0.88)
	var ct := Color(0.66, 0.68, 0.68)
	_base(Rect2(-hw, -hd, w, d))
	var r1 := minf(2.4, hw * 0.25)          # avanço da água de baixo (íngreme)
	var y1 := H + r1 * tan(deg_to_rad(60.0))
	var yr := y1 + (hw - r1) * tan(deg_to_rad(23.0))
	var pg := minf(w * 0.3, 5.0)
	var gh := 3.9
	var fr_b := [{"c": 0.0, "w": pg, "b": 0.0, "t": hm + 0.1, "tipo": "vao"}]
	var fr_c := [{"c": 0.0, "w": pg, "b": -hm, "t": gh - hm, "tipo": "vao"}]
	var xb := rng.randf_range(-hw + 2.0, hw - 2.0)
	var bk_b := [{"c": xb, "w": PW, "b": 0.0, "t": hm + 0.1, "tipo": "vao"}]
	var bk_c := [{"c": xb, "w": PW, "b": -hm, "t": PH - hm, "tipo": "porta"}]
	ocup.append([0, Rect2(-pg * 0.5 - 0.6, hd - 4.5, pg + 1.2, 4.5)])
	ocup.append([0, Rect2(xb - 1.0, -hd, 2.0, 2.2)])
	var jan_l := []
	var lf_c := []
	var rt_c := []
	for s: float in [-1.0, 1.0]:
		for zc: float in vagas(-hd + 1.2, hd - 1.2, [], 1.2, 3.6, 0.5):
			var v := {"c": zc, "w": 1.2, "b": 1.05 - hm, "t": 2.4 - hm, "tipo": "vao"}
			jan_l.append([s, zc])
			if s < 0.0:
				lf_c.append(v)
			else:
				rt_c.append(v)
	var mb := "pedra" if rng.randf() < 0.5 else "concreto"
	var cmb := Color(0.86, 0.82, 0.76)
	parede(0, hd - e * 0.5, -hw, hw, 0.0, hm, e, 1, fr_b, mb, mb, cmb)
	parede(0, hd - e * 0.5, -hw, hw, hm, H, e, 1, fr_c, "madeira", "madeira", cw)
	parede(0, -hd + e * 0.5, -hw, hw, 0.0, hm, e, -1, bk_b, mb, mb, cmb)
	parede(0, -hd + e * 0.5, -hw, hw, hm, H, e, -1, bk_c, "madeira", "madeira", cw)
	parede(1, -hw + e * 0.5, -hd + e, hd - e, 0.0, hm, e, -1, [], mb, mb, cmb)
	parede(1, -hw + e * 0.5, -hd + e, hd - e, hm, H, e, -1, lf_c, "madeira", "madeira", cw)
	parede(1, hw - e * 0.5, -hd + e, hd - e, 0.0, hm, e, 1, [], mb, mb, cmb)
	parede(1, hw - e * 0.5, -hd + e, hd - e, hm, H, e, 1, rt_c, "madeira", "madeira", cw)
	# janelas com quadro branco (vidro inteiro, sem cruz)
	for jj: Array in jan_l:
		var s: float = jj[0]
		var zc: float = jj[1]
		var pc := s * (hw - e * 0.5)
		K.vidro(P(Vector3(pc, 1.05, zc - 0.6)), P(Vector3(pc, 1.05, zc + 0.6)), P(Vector3(pc, 2.4, zc + 0.6)), P(Vector3(pc, 2.4, zc - 0.6)), 0)
		conta.vidros += 1
		var xo := s * hw
		for q: Array in [[zc - 0.7, zc + 0.7, 0.95, 1.05], [zc - 0.7, zc + 0.7, 2.4, 2.5], [zc - 0.7, zc - 0.6, 1.05, 2.4], [zc + 0.6, zc + 0.7, 1.05, 2.4]]:
			bx(_g6("pintura"), Vector3(xo - s * 0.12, float(q[2]), float(q[0])), Vector3(xo + s * 0.04, float(q[3]), float(q[1])), false, cb)
	# cantos e rodapé brancos
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			bx(_g6("pintura"), Vector3(sx * hw - 0.1, hm, sz * hd - 0.1), Vector3(sx * hw + 0.1, H, sz * hd + 0.1), false, cb)
	# ---- telhado holandês
	var ov := 0.45
	var oz := 0.4
	var es := 0.07
	var z0 := -hd - oz
	var z1 := hd + oz
	var t1 := tan(deg_to_rad(60.0))
	for s: float in [-1.0, 1.0]:
		var pe := Vector3(s * (hw + ov), H - ov * t1, 0)
		var pq := Vector3(s * (hw - r1), y1, 0)
		var pr := Vector3(0.0, yr, 0)
		for par: Array in [[pe, pq], [pq, pr]]:
			var lo: Vector3 = par[0]
			var hi: Vector3 = par[1]
			var A := Vector3(hi.x, hi.y, z0)
			var B := Vector3(hi.x, hi.y, z1)
			var C := Vector3(lo.x, lo.y, z1)
			var D := Vector3(lo.x, lo.y, z0)
			var dd := hi - lo
			var nl := Vector3(dd.y * s, absf(dd.x), 0.0).normalized()
			var ev := (A - D).normalized()
			_gplano("zinco", A, B, C, D, nl, Vector3(0, 0, 1), ev, ct, D)
			var dn := -nl * es
			_gplano("madeira", A + dn, B + dn, C + dn, D + dn, -nl, Vector3(0, 0, 1), ev, Color(0.6, 0.5, 0.42), D)
			K.col_quad(P(A), P(B), P(C), P(D))
			for zz: float in [z0, z1]:
				K.viga("pintura", P(Vector3(hi.x, hi.y + 0.02, zz)), P(Vector3(lo.x, lo.y + 0.02, zz)), 0.12, 0.2, cb)
		# quebra e beiral (frisos brancos), cumeeira
		K.viga("pintura", P(Vector3(pq.x, pq.y + 0.04, z0)), P(Vector3(pq.x, pq.y + 0.04, z1)), 0.14, 0.1, cb)
		bx(_g6("pintura"), Vector3(pe.x - 0.08, pe.y - 0.22, z0), Vector3(pe.x + 0.08, pe.y + 0.02, z1), false, cb)
	K.viga("tinta", P(Vector3(0.0, yr + 0.06, z0)), P(Vector3(0.0, yr + 0.06, z1)), 0.4, 0.1, Color(0.5, 0.52, 0.52))
	# oitões (pentágono) por fora e por dentro
	for s: float in [-1.0, 1.0]:
		for lado: Array in [[s * hd, cw, 1.0], [s * (hd - e), Color(0.9, 0.86, 0.8), -1.0]]:
			var zz: float = lado[0]
			var cc: Color = lado[1]
			var nw := (T.basis * Vector3(0, 0, s * float(lado[2]))).normalized()
			K.face_n("madeira", P(Vector3(-hw, H, zz)), P(Vector3(hw, H, zz)), P(Vector3(hw - r1, y1, zz)), P(Vector3(-hw + r1, y1, zz)), nw, cc)
			K.tri_w("madeira", P(Vector3(-hw + r1, y1, zz)), P(Vector3(hw - r1, y1, zz)), P(Vector3(0.0, yr, zz)), nw, cc)
		K.col_quad(P(Vector3(-hw, H, s * hd)), P(Vector3(hw, H, s * hd)), P(Vector3(hw - r1, y1, s * hd)), P(Vector3(-hw + r1, y1, s * hd)))
		K.col_tri(P(Vector3(-hw + r1, y1, s * hd)), P(Vector3(hw - r1, y1, s * hd)), P(Vector3(0.0, yr, s * hd)))
	# porta do palheiro (frente) e beiral do guincho com a viga e a roldana
	var yp0 := y1 - 1.2
	var yp1 := yp0 + 1.9
	bx(_g6("madeira"), Vector3(-0.85, yp0, hd), Vector3(0.85, yp1, hd + 0.05), false, cw * Color(0.85, 0.85, 0.85))
	for q: Array in [[-0.95, 0.95, yp0 - 0.1, yp0], [-0.95, 0.95, yp1, yp1 + 0.1], [-0.95, -0.85, yp0, yp1], [0.85, 0.95, yp0, yp1]]:
		bx(_g6("pintura"), Vector3(float(q[0]), float(q[2]), hd), Vector3(float(q[1]), float(q[3]), hd + 0.09), false, cb)
	K.viga("pintura", P(Vector3(-0.8, yp0 + 0.05, hd + 0.07)), P(Vector3(0.8, yp1 - 0.05, hd + 0.07)), 0.09, 0.03, cb)
	K.viga("pintura", P(Vector3(0.8, yp0 + 0.05, hd + 0.07)), P(Vector3(-0.8, yp1 - 0.05, hd + 0.07)), 0.09, 0.03, cb)
	var yh := yr - 0.15
	for s: float in [-1.0, 1.0]:
		var A := Vector3(0.0, yh + 0.55, hd)
		var B := Vector3(0.0, yh + 0.55, hd + 1.5)
		var C := Vector3(s * 1.1, yh - 0.1, hd + 1.5)
		var D := Vector3(s * 1.1, yh - 0.1, hd)
		_gplano("zinco", A, B, C, D, Vector3(s * 0.65, 1.1, 0).normalized(), Vector3(0, 0, 1), (A - D).normalized(), ct, D)
		_gplano("madeira", A, B, C, D, -Vector3(s * 0.65, 1.1, 0).normalized(), Vector3(0, 0, 1), (A - D).normalized(), Color(0.6, 0.5, 0.42), D)
	K.tri_w("madeira", P(Vector3(-1.1, yh - 0.1, hd + 1.5)), P(Vector3(1.1, yh - 0.1, hd + 1.5)), P(Vector3(0.0, yh + 0.55, hd + 1.5)), (T.basis * Vector3(0, 0, 1)).normalized(), cb)
	bx(_g6("madeira_escura"), Vector3(-0.1, yh - 0.45, hd - 0.3), Vector3(0.1, yh - 0.25, hd + 1.4), false)
	K.tubo("metal_escuro", P(Vector3(-0.06, yh - 0.6, hd + 1.2)), P(Vector3(0.06, yh - 0.6, hd + 1.2)), 0.14, 8)
	K.viga("tecido", P(Vector3(0.0, yh - 0.6, hd + 1.33)), P(Vector3(0.0, yp0 - 0.3, hd + 1.33)), 0.025, 0.025, Color(0.7, 0.6, 0.42))
	# portão de correr com X e rampa
	bx(_g6("concreto"), Vector3(-pg - 0.8, gy - 1.6, hd), Vector3(pg + 0.8, 0.0, hd + 0.7), true, Color(0.84, 0.82, 0.78))
	_gportao_correr(0.0, pg, gh, hd, cw, cb, "madeira", true)
	_grampa(-pg * 0.5 - 0.6, pg * 0.5 + 0.6, hd + 0.7, 1.4, 0.0, gy)
	# tesouras de madeira (seguem o telhado) por dentro
	K.alvo = "inte"
	var nf := maxi(2, int(ceil(d / 4.5)) + 1)
	for i in nf:
		var zz := lerpf(-hd + e + 0.3, hd - e - 0.3, float(i) / (nf - 1))
		for s: float in [-1.0, 1.0]:
			var pa := Vector3(s * (hw - e - 0.1), H - 0.2, zz)
			var pb := Vector3(s * (hw - r1 - 0.1), y1 - 0.25, zz)
			K.viga("madeira_escura", P(pa), P(pb), 0.14, 0.22, Color(0.9, 0.85, 0.8))
			K.viga("madeira_escura", P(pb), P(Vector3(0.0, yr - 0.3, zz)), 0.14, 0.22, Color(0.9, 0.85, 0.8))
		K.viga("madeira_escura", P(Vector3(-(hw - r1 - 0.1), y1 - 0.35, zz)), P(Vector3(hw - r1 - 0.1, y1 - 0.35, zz)), 0.12, 0.18, Color(0.9, 0.85, 0.8))
	K.alvo = "pred"
	# palheiro (mezanino nos fundos) com fardos, escada e esteios
	var zm0 := -hd + e
	var zm1 := -hd + e + minf(6.0, d * 0.42)
	var ym := 3.2
	laje(Rect2(-hw + e, zm0, w - 2 * e, zm1 - zm0), ym, 0.2, [], "piso_madeira", "madeira_escura")
	corrimao(Vector3(-hw + e, ym, zm1), Vector3(hw - e - 1.4, ym, zm1), 1.0, true, "madeira_escura", Color(0.9, 0.85, 0.8))
	var xa := hw - e - 1.25
	escada(1, zm1 + ESC_L, zm1, xa, xa + 1.2, 0.0, ym, "madeira", Color(0.8, 0.7, 0.58))
	ocup.append([0, Rect2(xa - 0.3, zm1, 1.6, ESC_L + 1.0)])
	ocup.append([0, Rect2(-hw, zm0, w, zm1 - zm0 + 0.2)])
	for i in int(w / 3.5):
		var xx := lerpf(-hw + 1.5, hw - 2.0, (i + 0.5) / int(w / 3.5))
		bx(_g6("madeira_escura"), Vector3(xx - 0.12, 0.0, zm1 - 0.25), Vector3(xx + 0.12, ym - 0.2, zm1 - 0.01), true, Color(0.9, 0.85, 0.8))
	K.alvo = "inte"
	for i in 7:
		var c := Vector3(rng.randf_range(-hw + 1.2, hw - 2.8), ym, rng.randf_range(zm0 + 0.6, zm1 - 0.8))
		var a := rng.randf_range(-0.3, 0.3) + (PI * 0.5 if rng.randf() < 0.5 else 0.0)
		bx_rot(_g6("palha"), c + Vector3(0, 0.25, 0), Vector3(1.1, 0.5, 0.5), a, true, Color(1.0, 0.95, 0.85))
		if rng.randf() < 0.5:
			bx_rot(_g6("palha"), c + Vector3(0, 0.75, 0), Vector3(1.1, 0.5, 0.5), a + rng.randf_range(-0.2, 0.2), true, Color(0.96, 0.92, 0.82))
	for i in 3:
		_loot(Vector3(lerpf(-hw + 2, hw - 3, i / 2.0), ym, (zm0 + zm1) * 0.5))
	# fardos e ferramentas embaixo
	for i in 6:
		var c := Vector3(rng.randf_range(-hw + 1.5, hw - 1.5), 0.0, rng.randf_range(zm1 + 1.0, hd - 4.0))
		var rr := Rect2(c.x - 0.8, c.z - 0.8, 1.6, 1.6)
		if not _livre(0, rr):
			continue
		ocup.append([0, rr])
		var a := rng.randf() * PI
		bx_rot(_g6("palha"), c + Vector3(0, 0.25, 0), Vector3(1.1, 0.5, 0.5), a, true, Color(1.0, 0.95, 0.85))
		bx_rot(_g6("palha"), c + Vector3(0.05, 0.75, 0.02), Vector3(1.1, 0.5, 0.5), a + 0.15, true, Color(0.96, 0.92, 0.82))
	K.alvo = "pred"
	quartos.append([0, Rect2(-hw + e, zm1, w - 2 * e, hd - e - zm1), "deposito"])
	_mobilia()

# ================================================================ hangar (telhado em arco, portão de folhas de correr)
## parede embaixo do arco (fachada do hangar), de x0 a x1, de y0 até a curva pts, no plano z (sg = lado de fora)
func _harco(pts: Array, x0: float, x1: float, y0: float, z: float, sg: float, cor: Color, ci: Color, colide := true) -> void:
	var nw := Vector3(0, 0, sg)
	for i in pts.size() - 1:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		var a := maxf(p0.x, x0)
		var bq := minf(p1.x, x1)
		if bq <= a + 0.01:
			continue
		var ya := lerpf(p0.y, p1.y, (a - p0.x) / (p1.x - p0.x))
		var yb := lerpf(p0.y, p1.y, (bq - p0.x) / (p1.x - p0.x))
		if ya <= y0 + 0.01 and yb <= y0 + 0.01:
			continue
		ya = maxf(ya, y0)
		yb = maxf(yb, y0)
		for lado: float in [1.0, -1.0]:
			var zz := z if lado > 0.0 else z - sg * 0.12
			_gq("chapa", Vector3(a, y0, zz), Vector3(bq, y0, zz), Vector3(bq, yb, zz), Vector3(a, ya, zz), nw * lado,
				Vector2(a / 2.0, -y0 / 2.0), Vector2(bq / 2.0, -y0 / 2.0), Vector2(bq / 2.0, -yb / 2.0), Vector2(a / 2.0, -ya / 2.0), cor if lado > 0.0 else ci)
		if colide:
			K.col_quad(P(Vector3(a, y0, z)), P(Vector3(bq, y0, z)), P(Vector3(bq, yb, z)), P(Vector3(a, ya, z)))

func hangar() -> void:
	var H := float(b.get("alto", 10.0))
	var hp := 4.0               # altura da parede lateral
	var e := 0.2
	var hm := 0.9
	var pal: Array = GP_PALETAS[rng.randi() % GP_PALETAS.size()]
	var cp: Color = pal[0]
	var cr: Color = pal[1]
	var cg: Color = pal[2]
	var ce: Color = pal[3]
	var ct: Color = [Color(0.74, 0.76, 0.77), Color(0.42, 0.52, 0.42), Color(0.62, 0.3, 0.24), Color(0.86, 0.86, 0.84)][rng.randi() % 4]
	var cm := Color(0.84, 0.82, 0.78)
	_base(Rect2(-hw, -hd, w, d))
	# ---- arco (elipse de x = -hw a hw, base em hp, topo em H): chapa com as nervuras seguindo o arco
	var seg := 14
	var pts := []
	for i in seg + 1:
		var a := PI * float(i) / seg
		pts.append(Vector2(-cos(a) * hw, hp + sin(a) * (H - hp)))
	var sacc := [0.0]
	for i in seg:
		sacc.append(float(sacc[i]) + ((pts[i + 1] as Vector2) - (pts[i] as Vector2)).length())
	var oz := 0.4
	for i in seg:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		var A := Vector3(p0.x, p0.y, hd + oz)
		var B := Vector3(p1.x, p1.y, hd + oz)
		var C := Vector3(p1.x, p1.y, -hd - oz)
		var D := Vector3(p0.x, p0.y, -hd - oz)
		var tg := Vector2(p1.x - p0.x, p1.y - p0.y).normalized()
		var nl := Vector3(-tg.y, tg.x, 0.0)
		if nl.dot(Vector3((p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5 - hp + 0.01, 0)) < 0.0:
			nl = -nl
		var v0 := -float(sacc[i]) / 2.0
		var v1 := -float(sacc[i + 1]) / 2.0
		_gq("chapa", A, B, C, D, nl, Vector2((hd + oz) / 2.0, v0), Vector2((hd + oz) / 2.0, v1), Vector2((-hd - oz) / 2.0, v1), Vector2((-hd - oz) / 2.0, v0), ct)
		var dn := -nl * 0.08
		_gq("chapa", A + dn, B + dn, C + dn, D + dn, -nl, Vector2((hd + oz) / 2.0, v0), Vector2((hd + oz) / 2.0, v1), Vector2((-hd - oz) / 2.0, v1), Vector2((-hd - oz) / 2.0, v0), Color(0.62, 0.63, 0.64))
		K.col_quad(P(A), P(B), P(C), P(D))
	# acabamento da beirada do arco (frente e fundos) e calhas
	for zz: float in [hd + oz, -hd - oz]:
		for i in range(0, seg, 2):
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[mini(i + 2, seg)]
			K.viga("tinta", P(Vector3(p0.x, p0.y + 0.04, zz)), P(Vector3(p1.x, p1.y + 0.04, zz)), 0.12, 0.18, cr)
	for s: float in [-1.0, 1.0]:
		bx(_g6("tinta"), Vector3(s * hw - 0.02, hp - 0.24, -hd - oz), Vector3(s * (hw + 0.24), hp - 0.02, hd + oz), false, cr)
		for zz: float in [-hd + 0.5, hd - 0.5]:
			K.tubo("tinta", P(Vector3(s * (hw + 0.14), hp - 0.2, zz)), P(Vector3(s * (hw + 0.14), gy + 0.1, zz)), 0.06, 6, cr, false)
	# exaustores na cumeeira
	for k in 3:
		_gexaustor(Vector3(0.0, H - 0.02, lerpf(-hd + 3.0, hd - 3.0, k / 2.0)))
	# ---- estrutura: arcos treliçados por dentro (de 2 em 2 trechos)
	K.alvo = "inte"
	var nf := maxi(3, int(ceil(d / 7.0)) + 1)
	for k in nf:
		var zz := lerpf(-hd + 0.5, hd - 0.5, float(k) / (nf - 1))
		for i in range(0, seg, 2):
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[mini(i + 2, seg)]
			K.viga("tinta", P(Vector3(p0.x * 0.985, p0.y - 0.22, zz)), P(Vector3(p1.x * 0.985, p1.y - 0.22, zz)), 0.18, 0.34, ce)
		for s: float in [-1.0, 1.0]:
			bx(_g6("tinta"), Vector3(s * (hw - e - 0.15) - 0.12, 0.0, zz - 0.15), Vector3(s * (hw - e - 0.15) + 0.12, hp, zz + 0.15), true, ce)
			ocup.append([0, Rect2(s * (hw - e - 0.15) - 0.3, zz - 0.35, 0.6, 0.7)])
	K.alvo = "pred"
	# ---- paredes laterais (mureta + chapa) com porta e janelas altas
	var zp := lerpf(-hd, hd, rng.randf_range(0.2, 0.45))
	# porta no meio do vão entre dois pórticos (a coluna não fica na frente da porta)
	if nf > 1:
		var passo := (2.0 * hd - 1.0) / (nf - 1)
		var kk := clampi(int(floor((zp + hd - 0.5) / passo)), 0, nf - 2)
		zp = -hd + 0.5 + passo * (kk + 0.5)
	var lf_b := [{"c": zp, "w": PW, "b": 0.0, "t": hm + 0.1, "tipo": "vao"}]
	var lf_c := [{"c": zp, "w": PW, "b": -hm, "t": PH - hm, "tipo": "porta"}]
	ocup.append([0, Rect2(-hw, zp - 1.0, 2.2, 2.0)])
	var rt_c := []
	var jans := []
	for s: float in [-1.0, 1.0]:
		for zc: float in vagas(-hd + 1.5, hd - 1.5, [Vector2(zp - 1.2, zp + 1.2)] if s < 0.0 else [], 2.4, 5.0, 0.5):
			var v := {"c": zc, "w": 2.4, "b": 2.6 - hm, "t": 3.6 - hm, "tipo": "vao"}
			jans.append([s, zc])
			if s < 0.0:
				lf_c.append(v)
			else:
				rt_c.append(v)
	parede(1, -hw + e * 0.5, -hd, hd, 0.0, hm, e, -1, lf_b, "concreto", "concreto", cm)
	parede(1, -hw + e * 0.5, -hd, hd, hm, hp, e, -1, lf_c, "chapa", "chapa", cp)
	parede(1, hw - e * 0.5, -hd, hd, 0.0, hm, e, 1, [], "concreto", "concreto", cm)
	parede(1, hw - e * 0.5, -hd, hd, hm, hp, e, 1, rt_c, "chapa", "chapa", cp)
	for jj: Array in jans:
		var s: float = jj[0]
		var zc: float = jj[1]
		_gjanela(1, s * (hw - e * 0.5), zc - 1.2, zc + 1.2, 2.6, 3.6, e, int(s), cr)
	for s: float in [-1.0, 1.0]:
		_gfaixa(1, s * hw, -hd, hd, hm - 0.03, hm + 0.05, 0.05, int(s), [Vector2(zp - 0.72, zp + 0.72)] if s < 0.0 else [], "tinta", cr)
	# ---- fundos: parede até hp com porta, e o arco fechado em cima
	var xb := hw * 0.4
	parede(0, -hd + e * 0.5, -hw + e, hw - e, 0.0, hm, e, -1, [{"c": xb, "w": PW, "b": 0.0, "t": hm + 0.1, "tipo": "vao"}], "concreto", "concreto", cm)
	parede(0, -hd + e * 0.5, -hw + e, hw - e, hm, hp, e, -1, [{"c": xb, "w": PW, "b": -hm, "t": PH - hm, "tipo": "porta"}], "chapa", "chapa", cp)
	ocup.append([0, Rect2(xb - 1.0, -hd, 2.0, 2.2)])
	_harco(pts, -hw, hw, hp, -hd, -1.0, cp, Color(0.86, 0.86, 0.84))
	# ---- frente: portão de folhas de correr no vão (pilares e viga), parede no resto até o arco
	var yv := minf(H - 2.2, 7.0)
	var sv := clampf((yv - hp) / (H - hp), 0.0, 1.0)
	var xo := hw * cos(asin(sv)) - 0.4
	for s: float in [-1.0, 1.0]:
		var xa := minf(s * xo, s * hw)
		var xz := maxf(s * xo, s * hw)
		bx(_g6("concreto"), Vector3(xa, 0.0, hd - e), Vector3(xz, hm, hd), true, cm)
		bx(_g6("chapa"), Vector3(xa, hm, hd - 0.12), Vector3(xz, hp, hd), true, cp)
		_harco(pts, xa, xz, hp, hd, 1.0, cp, Color(0.86, 0.86, 0.84))
	_harco(pts, -xo, xo, yv, hd, 1.0, cp, Color(0.86, 0.86, 0.84))
	# pilares e viga do portão com faixas de aviso
	for s: float in [-1.0, 1.0]:
		bx(_g6("tinta"), Vector3(s * xo - 0.25, 0.0, hd - 0.3), Vector3(s * xo + 0.25, yv, hd + 0.05), true, cr)
		bx(_g6("faixa"), Vector3(s * xo - 0.27, 0.0, hd - 0.32), Vector3(s * xo + 0.27, 1.6, hd + 0.07), false)
	bx(_g6("tinta"), Vector3(-xo - 0.25, yv, hd - 0.3), Vector3(xo + 0.25, yv + 0.6, hd + 0.05), true, cr)
	bx(_g6("faixa"), Vector3(-xo, yv - 0.02, hd - 0.32), Vector3(xo, yv + 0.25, hd + 0.07), false)
	# número do hangar e luminárias
	var num := 1 + int(absf(float(b.x)) + absf(float(b.z))) % 9
	var cn := Rect2(((num - 1) % 8) / 8.0 + 0.004, 0.25 + float((num - 1) / 8) / 16.0 + 0.003, 1.0 / 8.0 - 0.008, 1.0 / 16.0 - 0.006)
	var tn := minf(2.6, (H - yv - 0.6) * 1.2)
	var yn := yv + 0.6 + minf(1.3, (H - yv - 0.6) * 0.6) * 0.5 + 0.1
	bx(["metal_escuro", "metal_escuro", "letreiros", "metal_escuro", "metal_escuro", "metal_escuro"], Vector3(-tn * 0.5, yn - tn * 0.25, hd), Vector3(tn * 0.5, yn + tn * 0.25, hd + 0.06), false, Color.WHITE, {"uvr": cn})
	for s: float in [-1.0, 1.0]:
		_gluminaria(s * xo * 0.5, yv + 0.3, hd + 0.05)
	# folhas do portão (correm num trilho no chão e numa guia embaixo da viga): umas empilhadas em cada lado
	var lw := (2.0 * xo) / 6.0 + 0.15
	bx(_g6("metal_escuro"), Vector3(-xo, 0.0, hd + 0.06), Vector3(xo, 0.04, hd + 0.5), false)
	var nl := 1 + rng.randi() % 3
	var nr := 1 + rng.randi() % 3
	for lado: Array in [[-1.0, nl], [1.0, nr]]:
		var s: float = lado[0]
		for k in int(lado[1]):
			var zz := hd + 0.12 + k * 0.13
			var x1 := s * (xo - 0.1 - k * 0.35)
			var x0 := x1 - s * lw
			var xa := minf(x0, x1)
			var xz := maxf(x0, x1)
			bx(_g6("chapa"), Vector3(xa, 0.04, zz), Vector3(xz, yv - 0.05, zz + 0.1), true, cg)
			for yy: float in [0.04, yv * 0.5 - 0.06, yv - 0.17]:
				bx(_g6("tinta"), Vector3(xa, yy, zz + 0.1), Vector3(xz, yy + 0.12, zz + 0.13), false, cr)
	# piso: faixa amarela no meio, faixa de aviso na soleira, pátio de concreto com rampa
	bx(_g6("tinta"), Vector3(-0.08, 0.0, -hd + 1.0), Vector3(0.08, 0.012, hd - 0.4), false, Color(0.95, 0.78, 0.12))
	bx(_g6("concreto"), Vector3(-xo - 0.5, gy - 1.6, hd), Vector3(xo + 0.5, 0.0, hd + 2.0), true, Color(0.82, 0.8, 0.76))
	_grampa(-xo - 0.5, xo + 0.5, hd + 2.0, 1.6, 0.0, gy)
	# ---- carga e loot
	_gcarga("hangar", hp, e)
	quartos.append([0, Rect2(-hw + 1.0, -hd + 1.0, w - 2.0, d - 2.0), "deposito"])
	_mobilia()

# ================================================================ posto (cobertura das bombas)
func cobertura_posto() -> void:
	var H := 5.4
	var cb := Color(0.97, 0.97, 0.95)
	var cm := Color(0.8, 0.12, 0.1)          # cor da bandeira (vermelho da placa "POSTO MIRAGEM")
	# pátio de concreto
	bx(_g6("concreto"), Vector3(-hw - 3, gy - 1.6, -hd - 3), Vector3(hw + 3, 0.0, hd + 3), true, Color(0.82, 0.8, 0.76), {"skip": 32})
	# colunas revestidas (base vermelha)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(sx * (hw - 2.5), 0, sz * (hd - 2.5))
			bx(_g6("tinta"), c + Vector3(-0.32, 1.2, -0.32), c + Vector3(0.32, H, 0.32), false, cb, {"skip": 48})
			bx(_g6("tinta"), c + Vector3(-0.34, 0.0, -0.34), c + Vector3(0.34, 1.2, 0.34), false, cm, {"skip": 32})
			_col(c + Vector3(-0.34, 0, -0.34), c + Vector3(0.34, H, 0.34))
	# laje (forro branco) e testeira alta: nome na frente e atrás, faixas vermelhas
	bx(_g6("tinta"), Vector3(-hw, H, -hd), Vector3(hw, H + 0.35, hd), true, Color(0.93, 0.93, 0.92))
	var uv := Rect2(0, 0.004, 1, 1.0 / 8.0 - 0.008)
	for s: float in [1.0, -1.0]:
		var fm := ["tinta", "tinta", "placas" if s > 0 else "tinta", "placas" if s < 0 else "tinta", "tinta", "tinta"]
		bx(fm, Vector3(-hw - 0.05, H + 0.35, s * hd - 0.05), Vector3(hw + 0.05, H + 1.35, s * hd + 0.05), true, Color.WHITE, {"uvr": uv, "skip": 32})
		bx(_g6("tinta"), Vector3(-hw - 0.08, H - 0.02, s * hd - 0.08), Vector3(hw + 0.08, H + 0.34, s * hd + 0.08), false, cm, {"skip": 16})
	for s: float in [1.0, -1.0]:
		bx(_g6("tinta"), Vector3(s * hw - 0.05, H + 0.35, -hd), Vector3(s * hw + 0.05, H + 1.35, hd), true, cb, {"skip": 32})
		bx(_g6("tinta"), Vector3(s * hw - 0.08, H - 0.02, -hd - 0.08), Vector3(s * hw + 0.08, H + 0.34, hd + 0.08), false, cm, {"skip": 16})
	# luminárias embutidas no forro
	for xx: float in [-hw * 0.45, hw * 0.45]:
		for zz: float in [-hd * 0.55, 0.0, hd * 0.55]:
			bx(_g6("pintura"), Vector3(xx - 1.1, H - 0.03, zz - 0.3), Vector3(xx + 1.1, H, zz + 0.3), false, Color(1.0, 1.0, 0.96), {"skip": 31})
	# ilhas com meio-fio pintado, bombas (frente pelo atlas "detalhes"), mangueiras e protetores
	for xx: float in [-hw * 0.45, hw * 0.45]:
		bx(["faixa", "faixa", "faixa", "faixa", "concreto", "faixa"], Vector3(xx - 0.7, 0.0, -hd + 3.0), Vector3(xx + 0.7, 0.22, hd - 3.0), true, Color(0.95, 0.95, 0.95), {"skip": 32})
		for zz: float in [-hd * 0.3, hd * 0.3]:
			var c := Vector3(xx, 0.22, zz)
			var bm := ["tinta", "tinta", "detalhes", "detalhes", "tinta", "tinta"]
			bx(bm, c + Vector3(-0.45, 0, -0.28), c + Vector3(0.45, 1.85, 0.28), true, Color.WHITE, {"uvr": RD_BOMBA, "cols": [cm, cm, Color.WHITE, Color.WHITE, cb, cb], "skip": 32})
			bx(_g6("tinta"), c + Vector3(-0.5, 1.85, -0.32), c + Vector3(0.5, 2.05, 0.32), false, cm, {"skip": 32})
			for sx: float in [-1.0, 1.0]:
				K.tubo("borracha", P(c + Vector3(sx * 0.47, 1.6, 0.0)), P(c + Vector3(sx * 0.62, 0.35, 0.12)), 0.025, 4, Color.WHITE, false)
				K.tubo("borracha", P(c + Vector3(sx * 0.62, 0.35, 0.12)), P(c + Vector3(sx * 0.48, 0.9, 0.29)), 0.025, 4, Color.WHITE, false)
			_loot(Vector3(xx + 1.3, 0.0, zz))
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(xx, 0.22, sz * (hd - 3.2))
			bx(_g6("faixa"), c + Vector3(-0.09, 0, -0.09), c + Vector3(0.09, 0.95, 0.09), true, Color.WHITE, {"skip": 32})
	# totem de preços (fora da cobertura, numa ponta do pátio)
	var tx := hw + 1.6
	var tz := hd + 1.6
	for dx: float in [-0.9, 0.9]:
		bx(_g6("tinta"), Vector3(tx + dx - 0.12, 0.0, tz - 0.12), Vector3(tx + dx + 0.12, 5.4, tz + 0.12), true, Color(0.55, 0.56, 0.58), {"skip": 32})
	bx(["tinta", "tinta", "letreiros", "letreiros", "tinta", "tinta"], Vector3(tx - 1.3, 4.7, tz - 0.16), Vector3(tx + 1.3, 5.03, tz + 0.16), false, Color.WHITE, {"uvr": Rect2(0.0, 7.0 / 8.0 + 0.004, 1.0, 1.0 / 8.0 - 0.008), "cols": [cm, cm, Color.WHITE, Color.WHITE, cm, cm]})
	bx(["tinta", "tinta", "placas", "placas", "tinta", "tinta"], Vector3(tx - 1.3, 5.1, tz - 0.2), Vector3(tx + 1.3, 5.75, tz + 0.2), false, Color.WHITE, {"uvr": uv, "cols": [cm, cm, Color.WHITE, Color.WHITE, cm, cm]})

# ================================================================ plataforma da estação
func plataforma() -> void:
	var hp := 0.9
	var cc := Color(0.84, 0.82, 0.78)
	# corpo maciço até 1,6 m abaixo do chão: do lado do trilho o leito é mais baixo e não fica vão embaixo da beirada
	bx(_g6("concreto"), Vector3(-hw, gy - 1.6, -hd), Vector3(hw, hp, hd), true, cc, {"skip": 32})
	# beirada do lado do trilho (frente local +z): pingadeira de concreto saindo, faixa amarela e piso tátil
	bx(_g6("concreto"), Vector3(-hw, hp - 0.18, hd - 0.05), Vector3(hw, hp + 0.005, hd + 0.12), false, Color(0.9, 0.88, 0.84), {"skip": 32})
	bx(_g6("tinta"), Vector3(-hw, hp + 0.005, hd - 0.42), Vector3(hw, hp + 0.012, hd - 0.12), false, Color(0.96, 0.8, 0.12), {"skip": 32})
	bx(_g6("tinta"), Vector3(-hw, hp, -hd - 0.02), Vector3(hw, hp + 0.012, -hd + 0.25), false, Color(0.7, 0.68, 0.64), {"skip": 32})
	# rampas nas pontas
	for s: float in [-1.0, 1.0]:
		var xa: float = s * hw
		var xb: float = s * (hw + 4.5)
		var y0 := gy
		var A := Vector3(xa, hp, -hd)
		var B := Vector3(xa, hp, hd)
		var C := Vector3(xb, y0, hd)
		var D := Vector3(xb, y0, -hd)
		var nl := Vector3(s * (hp - y0), 4.5, 0).normalized()
		K.face_n("concreto", P(A), P(B), P(C), P(D), (T.basis * nl).normalized(), cc)
		for zz: float in [-hd, hd]:
			K.tri_w("concreto", P(Vector3(xa, hp, zz)), P(Vector3(xa, y0 - 0.2, zz)), P(Vector3(xb, y0, zz)), (T.basis * Vector3(0, 0, signf(zz))).normalized(), cc)
		var q0 := P(Vector3(minf(xa, xb), 0, -hd))
		var q1 := P(Vector3(maxf(xa, xb), 0, hd))
		var aw := axw(0)
		var pa := P(Vector3(xb, y0, 0))
		var pb2 := P(Vector3(xa, hp, 0))
		K.rampa(minf(q0.x, q1.x), maxf(q0.x, q1.x), minf(q0.z, q1.z), maxf(q0.z, q1.z), aw, pa.x if aw == 0 else pa.z, pb2.x if aw == 0 else pb2.z, pa.y, pb2.y)
		# guarda-corpo dos lados da rampa
		for zz: float in [-hd + 0.05, hd - 0.05]:
			K.viga("tinta", P(Vector3(xa, hp + 0.95, zz)), P(Vector3(xb, y0 + 0.95, zz)), 0.05, 0.05, Color(0.3, 0.42, 0.3))
			K.viga("tinta", P(Vector3(xb, y0, zz)), P(Vector3(xb, y0 + 0.95, zz)), 0.05, 0.05, Color(0.3, 0.42, 0.3))
	# cobertura no meio: pilares em "T" de aço verde, telhado de chapa em uma água, testeira e calha
	var cw := minf(40.0, w * 0.5)
	var nc := int(cw / 6.0) + 1
	var cv := Color(0.24, 0.4, 0.3)
	var yt := hp + 3.4
	for i in nc:
		var xx := lerpf(-cw * 0.5, cw * 0.5, float(i) / (nc - 1))
		bx(_g6("tinta"), Vector3(xx - 0.11, hp, -0.11), Vector3(xx + 0.11, yt, 0.11), true, cv, {"skip": 32})
		K.viga("tinta", P(Vector3(xx, yt - 0.9, 0.0)), P(Vector3(xx, yt - 0.05, -hd + 0.2)), 0.08, 0.12, cv)
		K.viga("tinta", P(Vector3(xx, yt - 0.9, 0.0)), P(Vector3(xx, yt + 0.15, hd - 0.2)), 0.08, 0.12, cv)
	K.viga("tinta", P(Vector3(-cw * 0.5, yt - 0.05, 0.0)), P(Vector3(cw * 0.5, yt - 0.05, 0.0)), 0.16, 0.24, cv)
	var A2 := Vector3(-cw * 0.5 - 0.5, yt + 0.32, hd + 0.4)
	var B2 := Vector3(cw * 0.5 + 0.5, yt + 0.32, hd + 0.4)
	var C2 := Vector3(cw * 0.5 + 0.5, yt - 0.02, -hd - 0.4)
	var D2 := Vector3(-cw * 0.5 - 0.5, yt - 0.02, -hd - 0.4)
	var nlt := Vector3(0, 2 * hd + 0.8, -0.34).normalized()
	var evt := (A2 - D2).normalized()
	_gplano("chapa", A2, B2, C2, D2, nlt, Vector3(1, 0, 0), evt, Color(0.78, 0.36, 0.28), D2)
	_gplano("tinta", A2 - nlt * 0.06, B2 - nlt * 0.06, C2 - nlt * 0.06, D2 - nlt * 0.06, -nlt, Vector3(1, 0, 0), evt, Color(0.85, 0.84, 0.8), D2)
	K.col_quad(P(A2), P(B2), P(C2), P(D2))
	for zz: float in [hd + 0.4, -hd - 0.4]:
		var yy := yt + 0.32 if zz > 0.0 else yt - 0.02
		bx(_g6("madeira"), Vector3(-cw * 0.5 - 0.55, yy - 0.3, zz - 0.02), Vector3(cw * 0.5 + 0.55, yy + 0.03, zz + 0.03), false, Color(0.92, 0.9, 0.84))
	bx(_g6("tinta"), Vector3(-cw * 0.5 - 0.5, yt - 0.26, -hd - 0.62), Vector3(cw * 0.5 + 0.5, yt - 0.06, -hd - 0.42), false, cv)
	# bancos (assento e encosto de ripas, pés de ferro), lixeiras e postes de luz
	for i in 4:
		var xx := lerpf(-cw * 0.4, cw * 0.4, i / 3.0)
		var zb := -hd + 0.75
		bx(_g6("madeira"), Vector3(xx - 0.95, hp + 0.42, zb - 0.22), Vector3(xx + 0.95, hp + 0.47, zb + 0.22), false, Color(0.95, 0.9, 0.82))
		bx(_g6("madeira"), Vector3(xx - 0.95, hp + 0.55, zb - 0.3), Vector3(xx + 0.95, hp + 0.9, zb - 0.25), false, Color(0.95, 0.9, 0.82))
		for sx: float in [-0.8, 0.8]:
			bx(_g6("tinta"), Vector3(xx + sx - 0.03, hp, zb - 0.3), Vector3(xx + sx + 0.03, hp + 0.9, zb + 0.2), false, Color(0.2, 0.22, 0.22))
		_col(Vector3(xx - 0.95, hp, zb - 0.3), Vector3(xx + 0.95, hp + 0.9, zb + 0.22))
		_loot(Vector3(xx + 2.0, hp, 0.0))
	for s: float in [-1.0, 1.0]:
		var xl := s * (cw * 0.5 + 6.0)
		if absf(xl) > hw - 1.0:
			continue
		bx(_g6("tinta"), Vector3(xl - 0.07, hp, -hd + 0.4), Vector3(xl + 0.07, hp + 4.2, -hd + 0.54), true, cv, {"skip": 32})
		K.viga("tinta", P(Vector3(xl, hp + 4.15, -hd + 0.47)), P(Vector3(xl, hp + 4.15, -hd + 1.5)), 0.06, 0.06, cv)
		bx(_g6("pintura"), Vector3(xl - 0.18, hp + 3.92, -hd + 1.25), Vector3(xl + 0.18, hp + 4.1, -hd + 1.7), false, Color(1.0, 0.98, 0.9))
		K.cilindro("tinta", P(Vector3(xl + 0.6 * s, hp, -hd + 0.5)), 0.22, 0.8, 7, Color(0.3, 0.45, 0.32), true)
	# placa com o nome da estação pendurada na cobertura e relógio
	var uv := Rect2(0, 7.0 / 8.0 + 0.004, 1, 1.0 / 8.0 - 0.008)
	bx(["metal_escuro", "metal_escuro", "placas", "placas", "metal_escuro", "metal_escuro"], Vector3(-3.0, yt - 1.25, -0.06), Vector3(3.0, yt - 0.55, 0.06), false, Color.WHITE, {"uvr": uv})
	for sx: float in [-2.6, 2.6]:
		bx(_g6("metal_escuro"), Vector3(sx - 0.02, yt - 0.55, -0.02), Vector3(sx + 0.02, yt - 0.1, 0.02), false)
	K.tubo("pintura", P(Vector3(5.0, yt - 0.95, -0.07)), P(Vector3(5.0, yt - 0.95, 0.07)), 0.3, 10, Color(0.96, 0.95, 0.9), true)
	bx(_g6("metal_escuro"), Vector3(4.98, yt - 0.65, -0.02), Vector3(5.02, yt - 0.1, 0.02), false)

# ================================================================ torre de vigia (escada a 44°, cabine aberta)
func torre_vigia() -> void:
	var hp := 6.0
	var s := hw
	var ca := Color(0.42, 0.45, 0.36)        # aço verde-oliva
	var cc := Color(0.86, 0.84, 0.8)
	bx(_g6("concreto"), Vector3(-s, gy - 1.6, -s), Vector3(s, 0.0, s), true, Color(0.8, 0.78, 0.74), {"skip": 32})
	# pernas de aço (base de concreto) com contraventamento em X nas 4 faces
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(sx * (s - 0.2), 0, sz * (s - 0.2))
			bx(_g6("concreto"), c + Vector3(-0.3, 0, -0.3), c + Vector3(0.3, 0.45, 0.3), true, cc, {"skip": 32})
			bx(_g6("tinta"), c + Vector3(-0.14, 0.45, -0.14), c + Vector3(0.14, hp - 0.25, 0.14), true, ca, {"skip": 48})
	var e := s - 0.2
	for f in 4:
		var a: Vector3
		var bq: Vector3
		match f:
			0:
				a = Vector3(-e, 0, e)
				bq = Vector3(e, 0, e)
			1:
				a = Vector3(e, 0, -e)
				bq = Vector3(-e, 0, -e)
			2:
				a = Vector3(-e, 0, -e)
				bq = Vector3(-e, 0, e)
			_:
				a = Vector3(e, 0, e)
				bq = Vector3(e, 0, -e)
		for k in 2:
			var y0 := 0.6 + k * 2.6
			var y1 := y0 + 2.6
			if f == 2 and k == 0:
				continue
			K.viga("tinta", P(a + Vector3(0, y0, 0)), P(bq + Vector3(0, y1, 0)), 0.07, 0.07, ca)
			K.viga("tinta", P(bq + Vector3(0, y0, 0)), P(a + Vector3(0, y1, 0)), 0.07, 0.07, ca)
			K.viga("tinta", P(a + Vector3(0, y1, 0)), P(bq + Vector3(0, y1, 0)), 0.09, 0.09, ca)
	# dois lances de 3 m (44°) por dentro, faixas lado a lado
	var la := Rect2(-s + 0.45, -s + 0.45, 3.1, 1.0)
	var lb := Rect2(-s + 0.45, -s + 1.45, 3.1, 1.0)
	escada(0, la.position.x, la.end.x, la.position.y, la.end.y, 0.0, 3.0, "tinta", Color(0.5, 0.52, 0.46))
	bx(_g6("tinta"), Vector3(la.end.x, 2.85, la.position.y), Vector3(s - 0.2, 3.0, lb.end.y), true, Color(0.5, 0.52, 0.46))
	escada(0, lb.end.x, lb.position.x, lb.position.y, lb.end.y, 3.0, hp, "tinta", Color(0.5, 0.52, 0.46))
	# piso da cabine com o buraco da escada
	laje(Rect2(-s, -s, 2 * s, 2 * s), hp, 0.25, [lb], "concreto", "concreto")
	corrimao(Vector3(lb.position.x + 1.0, hp, lb.end.y), Vector3(lb.end.x, hp, lb.end.y))
	corrimao(Vector3(lb.end.x, hp, lb.position.y), Vector3(lb.end.x, hp, lb.end.y))
	# cabine: mureta de chapa com sacos de areia em cima, colunas e telhado de quatro águas
	var y0 := hp
	var ch := Color(0.55, 0.58, 0.48)
	parede(0, s - 0.1, -s, s, y0, y0 + 1.0, 0.2, 1, [], "chapa", "chapa", ch)
	parede(0, -s + 0.1, -s, s, y0, y0 + 1.0, 0.2, -1, [], "chapa", "chapa", ch)
	parede(1, -s + 0.1, -s + 0.2, s - 0.2, y0, y0 + 1.0, 0.2, -1, [], "chapa", "chapa", ch)
	parede(1, s - 0.1, -s + 0.2, s - 0.2, y0, y0 + 1.0, 0.2, 1, [], "chapa", "chapa", ch)
	for f in 4:
		var q0: Vector3
		var q1: Vector3
		match f:
			0:
				q0 = Vector3(-s, y0 + 1.0, s - 0.3)
				q1 = Vector3(s, y0 + 1.3, s + 0.05)
			1:
				q0 = Vector3(-s, y0 + 1.0, -s - 0.05)
				q1 = Vector3(s, y0 + 1.3, -s + 0.3)
			2:
				q0 = Vector3(-s - 0.05, y0 + 1.0, -s + 0.3)
				q1 = Vector3(-s + 0.3, y0 + 1.3, s - 0.3)
			_:
				q0 = Vector3(s - 0.3, y0 + 1.0, -s + 0.3)
				q1 = Vector3(s + 0.05, y0 + 1.3, s - 0.3)
		bx(_g6("sacos"), q0, q1, true, Color(1.0, 0.97, 0.9), {"skip": 32})
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(sx * (s - 0.15), y0 + 1.3, sz * (s - 0.15))
			bx(_g6("tinta"), c + Vector3(-0.07, 0, -0.07), c + Vector3(0.07, 1.25, 0.07), true, ca, {"skip": 48})
	var yr := y0 + 2.55
	var ov := 0.45
	var ap := Vector3(0.0, yr + 1.1, 0.0)
	var cn := [Vector3(-s - ov, yr, -s - ov), Vector3(s + ov, yr, -s - ov), Vector3(s + ov, yr, s + ov), Vector3(-s - ov, yr, s + ov)]
	for i in 4:
		var p0: Vector3 = cn[i]
		var p1: Vector3 = cn[(i + 1) % 4]
		var nl := (p1 - p0).cross(ap - p0).normalized()
		if nl.y < 0.0:
			nl = -nl
		K.tri_w("chapa", P(p0), P(p1), P(ap), (T.basis * nl).normalized(), Color(0.56, 0.6, 0.5))
		K.tri_w("tinta", P(p0 + Vector3(0, -0.06, 0)), P(p1 + Vector3(0, -0.06, 0)), P(ap + Vector3(0, -0.06, 0)), (T.basis * -nl).normalized(), Color(0.4, 0.42, 0.36))
		K.col_tri(P(p0), P(p1), P(ap))
		K.viga("tinta", P(p0 + Vector3(0, -0.05, 0)), P(p1 + Vector3(0, -0.05, 0)), 0.1, 0.14, ca)
	# holofote num canto e antena no topo
	var hl := Vector3(s - 0.25, y0 + 1.3, s - 0.25)
	bx(_g6("tinta"), hl + Vector3(-0.05, 0, -0.05), hl + Vector3(0.05, 0.35, 0.05), false, Color(0.25, 0.26, 0.26))
	K.tubo("tinta", P(hl + Vector3(-0.12, 0.5, -0.12)), P(hl + Vector3(0.22, 0.42, 0.22)), 0.2, 8, Color(0.3, 0.31, 0.32), true)
	K.viga("tinta", P(ap), P(ap + Vector3(0, 2.4, 0)), 0.04, 0.04, Color(0.25, 0.26, 0.26))
	_loot(Vector3(1.0, y0, 1.2))
	_loot(Vector3(-1.2, 0.0, 1.5))
	# sacos de areia em volta da base
	for i in 6:
		var a := TAU * i / 6.0
		var c := Vector3(cos(a) * (s + 1.0), 0.0, sin(a) * (s + 1.0))
		bx_rot(_g6("sacos"), c + Vector3(0, 0.3, 0), Vector3(1.4, 0.6, 0.5), -a + PI * 0.5, true, Color(1.0, 0.96, 0.88))
		bx_rot(_g6("sacos"), c + Vector3(0, 0.75, 0), Vector3(1.1, 0.3, 0.45), -a + PI * 0.5 + 0.05, false, Color(0.96, 0.92, 0.84))

# ================================================================ bunker
func bunker() -> void:
	var H := 2.7
	var e := 0.5
	var cc := Color(0.78, 0.77, 0.72)
	bx(_g6("concreto"), Vector3(-hw, gy - 1.6, -hd), Vector3(hw, 0.0, hd), true, Color(0.75, 0.74, 0.7), {"skip": 32})
	var fr := [{"c": 0.0, "w": PW, "b": 0.0, "t": PH, "tipo": "porta"}]
	for c: float in [-hw * 0.6, hw * 0.6]:
		fr.append({"c": c, "w": 1.2, "b": 1.25, "t": 1.55, "tipo": "vao"})
	var sl := [{"c": 0.0, "w": 1.6, "b": 1.25, "t": 1.55, "tipo": "vao"}]
	parede(0, hd - e * 0.5, -hw, hw, 0.0, H, e, 1, fr, "concreto", "concreto", cc)
	parede(0, -hd + e * 0.5, -hw, hw, 0.0, H, e, -1, sl, "concreto", "concreto", cc)
	parede(1, -hw + e * 0.5, -hd + e, hd - e, 0.0, H, e, -1, sl, "concreto", "concreto", cc)
	parede(1, hw - e * 0.5, -hd + e, hd - e, 0.0, H, e, 1, sl, "concreto", "concreto", cc)
	# frestas: verga de aço por fora em cada uma
	for v: Array in [[0, hd, 1.0, -hw * 0.6, 1.2], [0, hd, 1.0, hw * 0.6, 1.2], [0, -hd, -1.0, 0.0, 1.6], [1, -hw, -1.0, 0.0, 1.6], [1, hw, 1.0, 0.0, 1.6]]:
		var ax: int = v[0]
		var pf: float = v[1]
		var sg: float = v[2]
		var c: float = v[3]
		var lg: float = v[4]
		bx(_g6("metal_escuro"), _gpp(ax, pf, c - lg * 0.5 - 0.15, 1.55, 0.0), _gpp(ax, pf, c + lg * 0.5 + 0.15, 1.68, sg * 0.12), false)
		bx(_g6("concreto"), _gpp(ax, pf, c - lg * 0.5 - 0.1, 1.12, 0.0), _gpp(ax, pf, c + lg * 0.5 + 0.1, 1.25, sg * 0.18), false, cc * Color(0.92, 0.92, 0.92))
	# laje grossa com terra por cima e aterro inclinado nos lados e nos fundos
	bx(["concreto", "concreto", "concreto", "concreto", "terra_piso", "concreto"], Vector3(-hw - 0.3, H, -hd - 0.3), Vector3(hw + 0.3, H + 0.45, hd + 0.3), true, cc)
	var yt := H + 0.45
	var ya := 1.0
	var ex := 1.5
	var ct := Color(1.18, 1.02, 0.8)
	for f in 3:
		var A: Vector3
		var B: Vector3
		var C: Vector3
		var D: Vector3
		match f:
			0:
				A = Vector3(-hw, ya, -hd)
				B = Vector3(hw, ya, -hd)
				C = Vector3(hw + ex, gy, -hd - ex)
				D = Vector3(-hw - ex, gy, -hd - ex)
			1:
				A = Vector3(-hw, ya, hd - 0.4)
				B = Vector3(-hw, ya, -hd)
				C = Vector3(-hw - ex, gy, -hd - ex)
				D = Vector3(-hw - ex, gy, hd - 1.2)
			_:
				A = Vector3(hw, ya, -hd)
				B = Vector3(hw, ya, hd - 0.4)
				C = Vector3(hw + ex, gy, hd - 1.2)
				D = Vector3(hw + ex, gy, -hd - ex)
		var nl := (B - A).cross(D - A).normalized()
		if nl.y < 0.0:
			nl = -nl
		K.face_n("terra_piso", P(A), P(B), P(C), P(D), (T.basis * nl).normalized(), ct)
		K.col_quad(P(A), P(B), P(C), P(D))
	for sx: float in [-1.0, 1.0]:
		var A := Vector3(sx * hw, ya, hd - 0.4)
		var C := Vector3(sx * (hw + ex), gy, hd - 1.2)
		K.tri_w("terra_piso", P(A), P(C), P(Vector3(sx * hw, gy, hd - 0.4)), (T.basis * Vector3(0, 0, 1)).normalized(), ct * Color(0.9, 0.9, 0.9))
	# sacos de areia em cima (frente) e muretas de sacos em chicana na porta
	for i in 4:
		var x := lerpf(-hw + 1.0, hw - 1.0, i / 3.0)
		bx_rot(_g6("sacos"), Vector3(x, yt + 0.25, hd - 0.05), Vector3(1.4, 0.5, 0.5), rng.randf_range(-0.06, 0.06), true, Color(1.0, 0.96, 0.88))
	for q: Array in [[Vector3(-1.6, 0.0, hd + 1.4), Vector3(2.0, 1.0, 0.55)], [Vector3(1.8, 0.0, hd + 2.3), Vector3(2.2, 1.0, 0.55)]]:
		var c: Vector3 = q[0]
		var sz: Vector3 = q[1]
		bx(_g6("sacos"), Vector3(c.x - sz.x * 0.5, gy, c.z - sz.z * 0.5), Vector3(c.x + sz.x * 0.5, gy + sz.y * 0.55, c.z + sz.z * 0.5), true, Color(1.0, 0.96, 0.88))
		bx(_g6("sacos"), Vector3(c.x - sz.x * 0.45, gy + sz.y * 0.55, c.z - sz.z * 0.45), Vector3(c.x + sz.x * 0.4, gy + sz.y, c.z + sz.z * 0.45), true, Color(0.95, 0.91, 0.83))
	# respiro e periscópio na laje
	K.tubo("tinta", P(Vector3(hw - 1.0, yt - 0.2, -hd + 1.0)), P(Vector3(hw - 1.0, yt + 0.9, -hd + 1.0)), 0.16, 6, Color(0.35, 0.37, 0.33), false)
	bx(_g6("tinta"), Vector3(hw - 1.25, yt + 0.9, -hd + 0.75), Vector3(hw - 0.75, yt + 1.05, -hd + 1.25), false, Color(0.3, 0.32, 0.28))
	# caixas de munição e material dentro (encostadas nas paredes)
	K.alvo = "inte"
	var cx0 := -hw + e + 0.5
	for i in 3:
		var c := Vector3(lerpf(cx0, hw - e - 1.0, i / 2.0), 0.0, -hd + e + 0.4)
		_gcaixote(c, rng.randf_range(-0.1, 0.1), Vector3(0.9, 0.5, 0.5), 3 + i % 2)
		if rng.randf() < 0.6:
			_gcaixote(c + Vector3(0, 0.5, 0), rng.randf_range(-0.15, 0.15), Vector3(0.8, 0.45, 0.45), 3 + (i + 1) % 2)
		ocup.append([0, Rect2(c.x - 0.6, c.z - 0.4, 1.2, 0.8)])
	K.alvo = "pred"
	quartos.append([0, Rect2(-hw + e, -hd + e, w - 2 * e, d - 2 * e), "deposito"])
	_mobilia()

# ================================================================ observatório (complexo)
## Complexo do observatório (tools/deserto/lugares.py observatorio()); b.parte escolhe a peça:
##   "cupula"   torre redonda de 24 lados com a cúpula grande: térreo com saguão, sala de controle, oficina e escada;
##              piso de observação com o telescópio (montagem equatorial alemã, tubo treliçado) apontado para a fenda;
##              varanda em volta no piso de cima (sacada de colunas sobre a entrada, escada de aço por fora);
##              cúpula de chapa pintada com gomos, nervuras, arcos na fenda e as duas portas da fenda abertas
##   "cupula_p" cúpula pequena com telescópio de garfo
##   "lab"      laboratório / prédio de controle (2 andares, terraço com antenas e estação do tempo, placa com o nome)
## b.fenda = para onde o telescópio aponta (graus, de +z local para +x).
func observatorio() -> void:
	_ob_mats()
	match String(b.get("parte", "cupula")):
		"lab":
			_ob_lab()
		"cupula_p":
			_ob_cupula_p()
		_:
			_ob_cupula()

## materiais próprios (mesmas camadas da textura dos prédios; entram no kit na primeira vez)
func _ob_mats() -> void:
	if K.MAT.has("ob_domo"):
		return
	K._m("ob_domo", "branco", 0.4, 0.2, Color(0.95, 0.96, 0.97), Vector2(9, 9))       # chapa pintada da cúpula
	K._m("ob_aco", "branco", 0.5, 0.15, Color(0.95, 0.95, 0.94), Vector2(1, 1))       # aço pintado (guarda-corpo, peças)
	K._m("ob_espelho", "branco", 0.06, 1.0, Color(0.92, 0.93, 0.95), Vector2(1, 1))
	K._m("ob_tela", "branco", 0.2, 0.0, Color(1, 1, 1), Vector2(1, 1))

const OB_CREME := Color(0.96, 0.94, 0.89)
const OB_AZUL := Color(0.22, 0.38, 0.62)
const OB_GUARDA := Color(0.9, 0.9, 0.88)

# ---------------------------------------------------------------- cúpula grande
func _ob_cupula() -> void:
	var ns := 24
	var ro := 7.5
	var ep := 0.3
	var ri := ro - ep
	var y1 := AND                     # piso de observação
	var yt := 6.0                     # topo da parede
	var rv := ro + 1.25               # beira da varanda
	var kv := 1.0 / cos(PI / ns)
	var fx := [[gy - 1.0, 0.5, "concreto", Color(0.68, 0.66, 0.62)], [0.5, 5.5, "reboco", OB_CREME],
		[5.5, 5.72, "pintura", OB_AZUL], [5.72, yt + 0.01, "reboco", OB_CREME]]
	var ci := Color(0.97, 0.96, 0.93)
	var co := Color(0.93, 0.93, 0.94)
	var cpiso := Color(0.72, 0.73, 0.74)
	# ---- alicerce e piso do térreo
	_ob_laje_poli(ro + 0.06, ns, 0.0, 0.25 - gy, [], "ladrilho", "concreto", Color(0.95, 0.94, 0.92), Color(0.7, 0.68, 0.64), true)
	# ---- paredes: térreo (porta da frente, porta do lado da oficina, janelas) e sala do telescópio (porta da sacada)
	for i in ns:
		var vb := []
		var vc := []
		if i == 0 or i == 6:
			vb.append({"u": 0.0, "w": PW, "b": 0.0, "t": PH, "tipo": "porta"})
		if i == 0:
			vc.append({"u": 0.0, "w": PW, "b": 0.0, "t": PH, "tipo": "porta"})
		if i in [3, 5, 9, 15, 19, 21]:
			vb.append({"u": 0.0, "w": 1.2, "b": 0.95, "t": 2.35, "tipo": "janela"})
		if i in [4, 8, 16, 20]:
			vc.append({"u": 0.0, "w": 1.2, "b": 0.95, "t": 2.3, "tipo": "janela"})
		_ob_lado(i, ns, ro, ep, 0.0, y1, vb, fx, "reboco_int", ci)
		_ob_lado(i, ns, ro, ep, y1, yt, vc, fx, "reboco_int", co)
	# ---- cinta no topo da parede (a cúpula fica em cima dela)
	var cc := Color(0.92, 0.91, 0.88)
	var ur := roundf(TAU * (ro + 0.12) / 2.4)
	K.torno("concreto", P(Vector3(0, yt, 0)), [Vector2(ro - 0.02, -0.02), Vector2(ro + 0.12, -0.02), Vector2(ro + 0.12, 0.3), Vector2(ri, 0.3)], 48, cc, Vector3.ONE, false, ur)
	K.torno("concreto", P(Vector3(0, yt, 0)), [Vector2(ri, 0.0), Vector2(ri, 0.3)], 48, cc * 0.85, Vector3.ONE, true, ur)
	# ---- piso de observação (buraco da escada)
	var esc := Rect2(-2.6, -6.0, 5.2, 1.2)
	_ob_laje_poli(ri + 0.12, ns, y1, LAJE, [esc], "concreto", "reboco_int", Color(0.86, 0.87, 0.88), ci)
	# ---- telescópio e cúpula (a fenda fica onde o eixo do tubo sai da esfera)
	var rd := ro + 0.06
	var hs := 0.45
	var yc := yt + 0.3 + hs
	# o telescópio aponta 35 graus para a direita da frente, 52 graus acima do horizonte (a fenda segue o tubo)
	var ps := deg_to_rad(35.0)
	var el := deg_to_rad(52.0)
	var dt := Vector3(sin(ps) * cos(el), sin(el), cos(ps) * cos(el))
	var ap := ps + deg_to_rad(150.0)
	var lat := deg_to_rad(32.0)
	var dp := Vector3(sin(ap) * cos(lat), sin(lat), cos(ap) * cos(lat))
	# coluna (pilar de concreto no térreo, pedestal de aço em cima)
	var hcol := 1.5
	var topo_col := y1 + hcol
	K.torno("pintura", P(Vector3(0, y1, 0)), [Vector2(0.66, 0.0), Vector2(0.66, 0.08), Vector2(0.56, 0.12), Vector2(0.5, hcol - 0.1), Vector2(0.72, hcol - 0.1), Vector2(0.72, hcol), Vector2(0.0, hcol)], 24, Color(0.86, 0.86, 0.84))
	_col(Vector3(-0.55, y1, -0.55), Vector3(0.55, topo_col, 0.55))
	var tel := _ob_tele_gem(Vector3(0, topo_col, 0), dt, dp, 1.0)
	var O: Vector3 = tel.O
	var cd := Vector3(0, yc, 0)
	var w0 := O - cd
	var bq := w0.dot(dt)
	var s_ex := -bq + sqrt(maxf(bq * bq - (w0.length_squared() - rd * rd), 0.0))
	var ex := O + dt * s_ex
	var psi := atan2(ex.x, ex.z)
	_ob_domo(cd, rd, hs, psi, 3.0, deg_to_rad(102.0), 36, 9, 0.1, Color(0.95, 0.96, 0.97), Color(0.8, 0.82, 0.85), 18)
	# ---- varanda em volta (laje, faixa azul, mãos-francesas, guarda-corpo)
	_ob_varanda(ns, ro, rv, y1, [23, 0, 1], [23, 0, 1, 11], [6, 12], OB_AZUL, cpiso)
	# ---- sacada sobre a entrada (alpendre de 4 colunas)
	var xb := rv * kv * sin(1.5 * TAU / ns)
	var zb0 := rv * kv * cos(1.5 * TAU / ns)
	var zb1 := ro + 2.8
	bx(["concreto", "concreto", "concreto", "concreto", "concreto", "concreto"], Vector3(-xb, y1 - 0.18, ro - 0.5), Vector3(xb, y1, zb1), true, cpiso)
	bx(_w6("pintura"), Vector3(-xb - 0.04, y1 - 0.34, zb1), Vector3(xb + 0.04, y1 + 0.06, zb1 + 0.04), false, OB_AZUL)
	for sg: float in [-1.0, 1.0]:
		var xs: float = sg * xb
		bx(_w6("pintura"), Vector3(xs - 0.02 if sg > 0 else xs - 0.04, y1 - 0.34, zb0 - 0.05), Vector3(xs + 0.04 if sg > 0 else xs + 0.02, y1 + 0.06, zb1 + 0.04), false, OB_AZUL)
		_ob_guarda(Vector3(xs - sg * 0.07, y1, zb0), Vector3(xs - sg * 0.07, y1, zb1 - 0.07), 1.05, true, OB_GUARDA, false, false)
	_ob_guarda(Vector3(-xb + 0.07, y1, zb1 - 0.07), Vector3(xb - 0.07, y1, zb1 - 0.07), 1.05, true, OB_GUARDA)
	for xc: float in [-xb + 0.32, -1.05, 1.05, xb - 0.32]:
		var pcl := Vector3(xc, -0.02, zb1 - 0.36)
		K.cilindro("concreto", P(pcl), 0.15, y1 - 0.16, 14, OB_CREME, false)
		bx(_w6("concreto"), Vector3(xc - 0.22, -0.02, zb1 - 0.58), Vector3(xc + 0.22, 0.3, zb1 - 0.14), false, Color(0.8, 0.79, 0.76))
		bx(_w6("concreto"), Vector3(xc - 0.24, y1 - 0.34, zb1 - 0.6), Vector3(xc + 0.24, y1 - 0.18, zb1 - 0.12), false, OB_CREME)
		_col(pcl + Vector3(-0.15, 0, -0.15), pcl + Vector3(0.15, y1 - 0.16, 0.15))
	# patamar da entrada (embaixo da sacada) e degrau
	bx(["concreto", "concreto", "concreto", "concreto", "concreto", "concreto"], Vector3(-xb - 0.2, gy - 1.6, ro - 0.3), Vector3(xb + 0.2, -0.02, zb1 + 0.25), true, Color(0.78, 0.77, 0.74))
	bx(_w6("concreto"), Vector3(-2.0, gy - 1.6, zb1 + 0.25), Vector3(2.0, -0.21, zb1 + 0.62), true, Color(0.74, 0.73, 0.7))
	# luminária no teto da sacada
	bx(_w6("plastico"), Vector3(-0.35, y1 - 0.24, ro + 1.3), Vector3(0.35, y1 - 0.18, ro + 1.6), false, Color(0.98, 0.97, 0.9))
	# degrau da porta do lado (oficina)
	bx(_w6("concreto"), Vector3(ro - 0.1, gy - 1.6, -1.0), Vector3(ro + 1.1, -0.02, 1.0), true, Color(0.76, 0.75, 0.72))
	# ---- escada de aço por fora (atrás), patamar ligando na varanda
	var zs0 := -(rv + 1.55)
	var zs1 := -(rv + 0.35)
	var xl1 := rv * kv * sin(PI / ns)
	var xl2 := xb
	_ob_escada_aco(0, xl1 - 5.4, xl1, zs0, zs1, gy, y1)
	bx(["metal", "metal", "metal", "metal", "concreto", "metal_escuro"], Vector3(xl1, y1 - 0.2, zs0), Vector3(xl2, y1 - 0.01, -rv + 0.5), true, cpiso)
	for xp: float in [xl1 + 0.12, xl2 - 0.12]:
		K.viga("metal_escuro", P(Vector3(xp, gy, zs0 + 0.12)), P(Vector3(xp, y1 - 0.2, zs0 + 0.12)), 0.14, 0.14, Color(0.6, 0.6, 0.6))
		_col(Vector3(xp - 0.07, gy, zs0 + 0.05), Vector3(xp + 0.07, y1 - 0.2, zs0 + 0.19))
	for sz: float in [zs0 + 0.1, zs1 - 0.1]:
		K.viga("metal_escuro", P(Vector3(xl1 - 2.4, gy, sz)), P(Vector3(xl1 - 2.4, lerpf(gy, y1, 3.0 / 5.4) - 0.3, sz)), 0.1, 0.1, Color(0.6, 0.6, 0.6))
	bx(_w6("concreto"), Vector3(xl1 - 6.2, gy - 1.6, zs0 - 0.1), Vector3(xl1 - 5.3, gy + 0.05, zs1 + 0.1), false, Color(0.76, 0.75, 0.72))
	_ob_guarda(Vector3(xl1 - 5.4, gy, zs0 + 0.04), Vector3(xl1, y1, zs0 + 0.04), 1.0, true, OB_GUARDA)
	_ob_guarda(Vector3(xl1 - 5.4, gy, zs1 - 0.04), Vector3(xl1, y1, zs1 - 0.04), 1.0, true, OB_GUARDA)
	_ob_guarda(Vector3(xl1, y1, zs0 + 0.04), Vector3(xl2 - 0.05, y1, zs0 + 0.04), 1.05, true, OB_GUARDA, false, true)
	_ob_guarda(Vector3(xl2 - 0.05, y1, zs0 + 0.04), Vector3(xl2 - 0.05, y1, -zb0), 1.05, true, OB_GUARDA, false, false)
	_ob_guarda(Vector3(xl1, y1, zs1 - 0.04), Vector3(xl1, y1, -rv + 0.02), 1.05, true, OB_GUARDA, false, false)
	# ---- térreo por dentro: saguão no meio, sala de controle (esquerda), oficina (direita), escada atrás
	K.alvo = "inte"
	var zf := (ri - 2.2 * sin(TAU / ns)) / cos(TAU / ns) + 0.08
	parede(1, -2.2, -3.4, zf, 0.0, y1 - LAJE, EPI, 0, [{"c": 2.0, "w": PWI, "b": 0.0, "t": PH, "tipo": "porta_in"}], "reboco_int", "reboco_int", ci)
	parede(1, 2.2, -3.4, zf, 0.0, y1 - LAJE, EPI, 0, [{"c": 2.0, "w": PWI, "b": 0.0, "t": PH, "tipo": "porta_in"}], "reboco_int", "reboco_int", ci)
	var xz := (ri + 3.4 * cos(TAU * 8.0 / ns)) / sin(TAU * 8.0 / ns) + 0.08
	parede(0, -3.4, -xz, -2.2 - EPI * 0.5, 0.0, y1 - LAJE, EPI, 0, [], "reboco_int", "reboco_int", ci)
	parede(0, -3.4, 2.2 + EPI * 0.5, xz, 0.0, y1 - LAJE, EPI, 0, [], "reboco_int", "reboco_int", ci)
	escada(0, 2.6, -2.6, -6.0, -4.8, 0.0, y1, "concreto", Color(0.8, 0.79, 0.76))
	K.cilindro("concreto", P(Vector3(0, 0, 0)), 0.85, y1 - LAJE, 20, Color(0.8, 0.79, 0.76), false)
	_col(Vector3(-0.73, 0.0, -0.73), Vector3(0.73, y1 - LAJE, 0.73))
	# guarda-corpo do buraco da escada (em cima)
	corrimao(Vector3(-2.6, y1, -4.8), Vector3(2.6, y1, -4.8))
	corrimao(Vector3(-2.6, y1, -6.0), Vector3(2.6, y1, -6.0))
	corrimao(Vector3(2.6, y1, -6.0), Vector3(2.6, y1, -4.8))
	_ob_mobilia_cupula(y1, tel)
	K.alvo = "pred"
	# ---- loot
	for p in [Vector3(-4.6, 0.0, 1.8), Vector3(-5.6, 0.0, 4.2), Vector3(5.6, 0.0, 1.6), Vector3(5.4, 0.0, -1.6), Vector3(0.0, 0.0, 4.4),
			Vector3(-3.4, 0.0, -5.4), Vector3(4.2, y1, 3.0), Vector3(-1.0, y1, -3.6), Vector3(-4.6, y1, 3.6), Vector3(0.0, y1, ro + 1.6),
			Vector3(-rv + 0.6, y1, -1.0)]:
		_loot(p)

## móveis da torre: sala de controle, oficina, saguão, depósito; em cima: plataforma ao lado do telescópio e console
func _ob_mobilia_cupula(y1: float, tel: Dictionary) -> void:
	var esc := Color(0.14, 0.15, 0.16)
	# sala de controle: bancada comprida encostada na parede dos fundos, monitores, cadeiras, racks
	_ob_bancada(Vector3(-4.2, 0.0, -2.95), 3.2, 0.8, 0, 4)
	for k in 2:
		var zr := 3.3 + k * 1.0
		bx(_w6("metal_escuro"), Vector3(-2.95, 0.0, zr), Vector3(-2.32, 2.0, zr + 0.62), true, esc)
		for j in 6:
			bx(_w6("plastico"), Vector3(-2.97, 0.25 + j * 0.28, zr + 0.06), Vector3(-2.94, 0.33 + j * 0.28, zr + 0.56), false, Color(0.3, 0.32, 0.34))
			bx(_w6("plastico"), Vector3(-2.99, 0.28 + j * 0.28, zr + 0.1), Vector3(-2.96, 0.31 + j * 0.28, zr + 0.14), false, Color(0.2, 0.9, 0.3) if (j + k) % 3 != 0 else Color(0.95, 0.6, 0.1))
	_movel("mesa", Vector3(-4.9, 0.0, 2.4), Vector2(1.0, 1.8), 0.76, 5)
	# telão na parede (esquerda)
	bx(_w6("metal_escuro"), Vector3(-7.19, 1.15, -1.0), Vector3(-7.13, 2.35, 1.0), false, esc)
	bx(_w6("ob_tela"), Vector3(-7.14, 1.2, -0.95), Vector3(-7.12, 2.3, 0.95), false, Color(0.16, 0.24, 0.4))
	# oficina: bancada, câmara de vácuo (aluminização do espelho), armário
	bx(["madeira", "madeira", "madeira", "madeira", "pintura", "madeira"], Vector3(2.6, 0.0, -3.3), Vector3(5.6, 0.92, -2.6), true, Color(0.62, 0.55, 0.48))
	bx(_w6("metal_escuro"), Vector3(3.0, 0.92, -3.1), Vector3(3.3, 1.12, -2.9), false, Color(0.3, 0.35, 0.5))
	bx(_w6("metal"), Vector3(4.4, 0.92, -3.2), Vector3(5.2, 1.3, -2.8), false, Color(0.7, 0.72, 0.74))
	var cv := Vector3(3.5, 0.0, 3.2)   # longe da janela (dá para pular para dentro)
	for sx: float in [-0.6, 0.6]:
		bx(_w6("metal_escuro"), cv + Vector3(sx - 0.05, 0.0, -0.5), cv + Vector3(sx + 0.05, 0.6, 0.5), false, esc)
	K.tubo("metal", P(cv + Vector3(-1.0, 1.15, 0)), P(cv + Vector3(1.0, 1.15, 0)), 0.62, 18, Color(0.82, 0.83, 0.85))
	K.tubo("metal_escuro", P(cv + Vector3(-1.12, 1.15, 0)), P(cv + Vector3(-1.0, 1.15, 0)), 0.68, 18, esc)
	_col(cv + Vector3(-1.15, 0.0, -0.65), cv + Vector3(1.05, 1.8, 0.65))
	_movel("armario", Vector3(2.6, 0.0, -1.2), Vector2(0.55, 1.4), 1.9, 2)
	# saguão: balcão (branco com frente azul) e painel
	bx(_w6("pintura"), Vector3(0.95, 0.0, 2.6), Vector3(1.55, 1.0, 4.2), true, Color(0.95, 0.95, 0.94))
	bx(_w6("pintura"), Vector3(0.92, 0.1, 2.65), Vector3(0.95, 0.9, 4.15), false, OB_AZUL)
	bx(_w6("madeira"), Vector3(0.85, 1.0, 2.55), Vector3(1.6, 1.05, 4.25), false, Color(0.75, 0.62, 0.5))
	bx(_w6("ob_tela"), Vector3(-2.15, 1.0, -1.6), Vector3(-2.13, 2.0, -0.2), false, Color(0.12, 0.2, 0.34))
	# depósito atrás da escada
	_movel("caixas", Vector3(-4.6, 0.0, -4.4), Vector2(1.1, 1.1), 1.0, 0)
	_movel("arquivo", Vector3(4.4, 0.0, -4.0), Vector2(0.6, 0.6), 1.4, 0)
	# ---- em cima: plataforma de aço ao lado do fim do tubo (degraus para fora), console de comando
	var O: Vector3 = tel.O
	var dtv: Vector3 = tel.dt
	var ins := O - dtv * 2.0
	var hz := Vector2(ins.x, ins.z)
	var u := hz.normalized()
	var q := hz + u * 1.7
	if q.length() > 4.8:
		q = q.normalized() * 4.8
	var hp := 0.9
	var ax := 0 if absf(u.x) >= absf(u.y) else 1
	var sgn := signf(u.x) if ax == 0 else signf(u.y)
	var qa := q.x if ax == 0 else q.y
	var qc := q.y if ax == 0 else q.x
	var a_n := qa - sgn * 0.6
	var a_f := qa + sgn * 0.6
	var cor_p := Color(0.42, 0.44, 0.46)
	var p0 := Vector3(minf(a_n, a_f), y1 + hp - 0.08, qc - 0.7) if ax == 0 else Vector3(qc - 0.7, y1 + hp - 0.08, minf(a_n, a_f))
	var p1 := Vector3(maxf(a_n, a_f), y1 + hp, qc + 0.7) if ax == 0 else Vector3(qc + 0.7, y1 + hp, maxf(a_n, a_f))
	bx(["metal", "metal", "metal", "metal", "metal", "metal_escuro"], p0, p1, true, cor_p)
	for ca: float in [p0.x + 0.06, p1.x - 0.06]:
		for cz: float in [p0.z + 0.06, p1.z - 0.06]:
			bx(_w6("metal_escuro"), Vector3(ca - 0.04, y1, cz - 0.04), Vector3(ca + 0.04, y1 + hp - 0.08, cz + 0.04), false, esc)
	_ob_escada_aco(ax, a_f + sgn * 1.3, a_f, qc - 0.5, qc + 0.5, y1, y1 + hp, cor_p)
	var yp := y1 + hp
	if ax == 0:
		_ob_guarda(Vector3(a_n, yp, qc - 0.66), Vector3(a_n, yp, qc + 0.66), 1.0, true, OB_GUARDA)
		_ob_guarda(Vector3(a_n, yp, qc - 0.66), Vector3(a_f, yp, qc - 0.66), 1.0, true, OB_GUARDA, false, true)
		_ob_guarda(Vector3(a_n, yp, qc + 0.66), Vector3(a_f, yp, qc + 0.66), 1.0, true, OB_GUARDA, false, true)
	else:
		_ob_guarda(Vector3(qc - 0.66, yp, a_n), Vector3(qc + 0.66, yp, a_n), 1.0, true, OB_GUARDA)
		_ob_guarda(Vector3(qc - 0.66, yp, a_n), Vector3(qc - 0.66, yp, a_f), 1.0, true, OB_GUARDA, false, true)
		_ob_guarda(Vector3(qc + 0.66, yp, a_n), Vector3(qc + 0.66, yp, a_f), 1.0, true, OB_GUARDA, false, true)
	# console: mesa com 3 monitores, de frente para o telescópio; racks do outro lado
	_ob_bancada(Vector3(-6.0, y1, 0.6), 2.4, 0.75, 3, 3)
	bx(_w6("metal_escuro"), Vector3(6.3, y1, -1.4), Vector3(6.95, y1 + 1.9, -0.4), true, esc)
	bx(_w6("metal_escuro"), Vector3(6.3, y1, -0.3), Vector3(6.95, y1 + 1.9, 0.7), true, Color(0.2, 0.22, 0.25))
	for k in 2:
		for j in 5:
			bx(_w6("plastico"), Vector3(6.27, y1 + 0.3 + j * 0.3, -1.3 + k * 1.1), Vector3(6.3, y1 + 0.36 + j * 0.3, -0.5 + k * 1.1), false, Color(0.3, 0.32, 0.34))
			bx(_w6("plastico"), Vector3(6.25, y1 + 0.32 + j * 0.3, -0.62 + k * 1.1), Vector3(6.28, y1 + 0.35 + j * 0.3, -0.56 + k * 1.1), false, Color(0.2, 0.9, 0.3) if (j + k) % 2 == 0 else Color(0.95, 0.3, 0.2))

## bancada de comando com monitores e cadeiras; c = centro (no chão), ld = lado da parede (0: -z, 1: +z, 2: +x, 3: -x)
func _ob_bancada(c: Vector3, larg: float, fundo: float, ld: int, nmon: int) -> void:
	var ax := Vector3(1, 0, 0) if ld < 2 else Vector3(0, 0, 1)
	var fr: Vector3 = [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][ld]   # para onde a frente olha
	var h := 0.76
	var lo := c - ax * (larg * 0.5) - fr * (fundo * 0.5)
	var hi := c + ax * (larg * 0.5) + fr * (fundo * 0.5)
	bx(["madeira", "madeira", "madeira", "madeira", "pintura", "madeira"], Vector3(minf(lo.x, hi.x), c.y + h - 0.05, minf(lo.z, hi.z)), Vector3(maxf(lo.x, hi.x), c.y + h, maxf(lo.z, hi.z)), false, Color(0.86, 0.85, 0.82))
	for sg: float in [-1.0, 1.0]:
		var pe := c + ax * (sg * (larg * 0.5 - 0.06))
		bx(_w6("metal_escuro"), pe - ax * 0.03 - fr * (fundo * 0.45), pe + ax * 0.03 + fr * (fundo * 0.45) + Vector3(0, h - 0.05, 0), false, Color(0.3, 0.3, 0.32))
	_col(Vector3(minf(lo.x, hi.x), c.y, minf(lo.z, hi.z)), Vector3(maxf(lo.x, hi.x), c.y + h, maxf(lo.z, hi.z)))
	for k in nmon:
		var t := (k + 0.5) / nmon - 0.5
		var m := c + ax * (t * (larg - 0.5)) - fr * (fundo * 0.25) + Vector3(0, h, 0)
		bx(_w6("metal_escuro"), m - ax * 0.05 - fr * 0.05, m + ax * 0.05 + fr * 0.05 + Vector3(0, 0.22, 0), false, Color(0.2, 0.2, 0.22))
		var s0 := m - ax * 0.27 - fr * 0.02 + Vector3(0, 0.2, 0)
		var s1 := m + ax * 0.27 + fr * 0.02 + Vector3(0, 0.55, 0)
		bx(_w6("plastico"), Vector3(minf(s0.x, s1.x), s0.y, minf(s0.z, s1.z)), Vector3(maxf(s0.x, s1.x), s1.y, maxf(s0.z, s1.z)), false, Color(0.1, 0.1, 0.11))
		var t0 := m - ax * 0.24 + fr * 0.025 + Vector3(0, 0.23, 0)
		var t1 := m + ax * 0.24 + fr * 0.03 + Vector3(0, 0.52, 0)
		var cor_t: Color = [Color(0.18, 0.32, 0.5), Color(0.12, 0.36, 0.3), Color(0.35, 0.22, 0.45), Color(0.4, 0.3, 0.16)][k % 4]
		bx(_w6("ob_tela"), Vector3(minf(t0.x, t1.x), t0.y, minf(t0.z, t1.z)), Vector3(maxf(t0.x, t1.x), t1.y, maxf(t0.z, t1.z)), false, cor_t)
		# teclado
		var kb := c + ax * (t * (larg - 0.5)) + fr * (fundo * 0.15) + Vector3(0, h, 0)
		bx(_w6("plastico"), kb - ax * 0.22 - fr * 0.08, kb + ax * 0.22 + fr * 0.08 + Vector3(0, 0.03, 0), false, Color(0.22, 0.22, 0.24))
	# cadeiras
	for k in maxi(1, nmon / 2):
		var t := (k + 0.5) / maxi(1, nmon / 2) - 0.5
		var cc := c + ax * (t * (larg - 0.6)) + fr * (fundo * 0.5 + 0.45)
		K.cilindro("metal_escuro", P(cc), 0.3, 0.06, 5, Color(0.25, 0.25, 0.27), true)
		K.cilindro("metal", P(cc + Vector3(0, 0.06, 0)), 0.03, 0.36, 6, Color(0.6, 0.6, 0.6), false)
		bx(_w6("tecido"), cc + Vector3(-0.24, 0.42, -0.24), cc + Vector3(0.24, 0.5, 0.24), false, Color(0.15, 0.2, 0.3))
		var enc := cc + fr * 0.24
		bx(_w6("tecido"), enc - ax * 0.22 - fr * 0.03 + Vector3(0, 0.5, 0), enc + ax * 0.22 + fr * 0.03 + Vector3(0, 1.05, 0), false, Color(0.15, 0.2, 0.3))

# ---------------------------------------------------------------- cúpula pequena
func _ob_cupula_p() -> void:
	var ns := 16
	var ro := 3.4
	var ep := 0.25
	var yt := 2.6
	var fx := [[gy - 1.0, 0.45, "concreto", Color(0.68, 0.66, 0.62)], [0.45, 2.1, "reboco", OB_CREME],
		[2.1, 2.28, "pintura", OB_AZUL], [2.28, yt + 0.01, "reboco", OB_CREME]]
	_ob_laje_poli(ro + 0.06, ns, 0.0, 0.25 - gy, [], "concreto", "concreto", Color(0.62, 0.63, 0.65), Color(0.7, 0.68, 0.64), true)
	for i in ns:
		var v := []
		if i == 0:
			v.append({"u": 0.0, "w": PW, "b": 0.0, "t": PH, "tipo": "porta"})
		if i in [5, 11]:
			v.append({"u": 0.0, "w": 1.1, "b": 0.9, "t": 2.2, "tipo": "janela"})
		_ob_lado(i, ns, ro, ep, 0.0, yt, v, fx, "reboco_int", Color(0.78, 0.8, 0.84))
	var cc := Color(0.92, 0.91, 0.88)
	var ur := roundf(TAU * (ro + 0.1) / 2.4)
	K.torno("concreto", P(Vector3(0, yt, 0)), [Vector2(ro - 0.02, -0.02), Vector2(ro + 0.1, -0.02), Vector2(ro + 0.1, 0.22), Vector2(ro - ep, 0.22)], 32, cc, Vector3.ONE, false, ur)
	K.torno("concreto", P(Vector3(0, yt, 0)), [Vector2(ro - ep, 0.0), Vector2(ro - ep, 0.22)], 32, cc * 0.85, Vector3.ONE, true, ur)
	var rd := ro + 0.04
	var hs := 0.22
	var yc := yt + 0.22 + hs
	var ps := deg_to_rad(float(b.get("fenda", -30.0)))
	var el := deg_to_rad(float(b.get("elev", 50.0)))
	var dt := Vector3(sin(ps) * cos(el), sin(el), cos(ps) * cos(el))
	# pilar e telescópio de garfo (o eixo de altura fica no centro da cúpula)
	var pc := Vector3(0, yc - 0.72, 0)
	K.torno("pintura", P(Vector3(0, 0, 0)), [Vector2(0.34, 0.0), Vector2(0.3, 0.1), Vector2(0.22, pc.y - 0.06), Vector2(0.32, pc.y - 0.06), Vector2(0.32, pc.y), Vector2(0.0, pc.y)], 16, Color(0.86, 0.86, 0.84))
	_col(Vector3(-0.3, 0.0, -0.3), Vector3(0.3, pc.y, 0.3))
	_ob_tele_garfo(pc, dt, 1.0)
	_ob_domo(Vector3(0, yc, 0), rd, hs, ps, 1.3, deg_to_rad(100.0), 24, 6, 0.06, Color(0.95, 0.96, 0.97), Color(0.8, 0.82, 0.85), 12, 0.14, 0.16)
	# degrau da porta, mesa e loot
	bx(_w6("concreto"), Vector3(-0.9, gy - 1.6, ro - 0.1), Vector3(0.9, -0.02, ro + 0.9), true, Color(0.76, 0.75, 0.72))
	K.alvo = "inte"
	_ob_bancada(Vector3(-2.45, 0.0, -1.2), 1.4, 0.6, 3, 1)
	K.alvo = "pred"
	_loot(Vector3(1.6, 0.0, -1.2))
	_loot(Vector3(-1.4, 0.0, 1.6))

## telescópio pequeno de garfo (tubo catadióptrico com para-sol); pc = topo do pilar; o eixo de altura fica 0,72 m acima
func _ob_tele_garfo(pc: Vector3, dt: Vector3, s: float) -> void:
	var up := Vector3.UP
	var hz := Vector3(dt.x, 0, dt.z).normalized()
	var ld := up.cross(hz).normalized()
	var cin := Color(0.62, 0.63, 0.65)
	var esc := Color(0.12, 0.12, 0.13)
	K.tubo("metal", P(pc), P(pc + up * (0.1 * s)), 0.3 * s, 18, cin)
	K.tubo("pintura", P(pc + up * (0.1 * s)), P(pc + up * (0.2 * s)), 0.26 * s, 18, Color(0.2, 0.2, 0.22))
	var ax := pc + up * (0.72 * s)
	var bh := Basis(ld, up, hz)
	for sg: float in [-1.0, 1.0]:
		_ob_cxb("pintura", pc + up * (0.45 * s) + ld * (sg * 0.36 * s), bh, Vector3(0.09, 0.56, 0.3) * s, Color(0.2, 0.2, 0.22))
		K.tubo("metal", P(ax + ld * (sg * 0.3 * s)), P(ax + ld * (sg * 0.42 * s)), 0.11 * s, 12, cin)
	_ob_cxb("pintura", pc + up * (0.2 * s), bh, Vector3(0.82, 0.08, 0.36) * s, Color(0.2, 0.2, 0.22))
	# tubo (traseira, corpo, para-sol)
	var r := 0.27 * s
	K.tubo("metal_escuro", P(ax - dt * (0.55 * s)), P(ax - dt * (0.42 * s)), r * 0.92, 20, esc)
	K.tubo("pintura", P(ax - dt * (0.42 * s)), P(ax + dt * (0.5 * s)), r, 20, Color(0.93, 0.93, 0.91))
	_ob_anel("pintura", ax + dt * (0.5 * s), ax + dt * (0.95 * s), r * 1.06, r * 0.98, 20, esc)
	K.tubo("ob_espelho", P(ax + dt * (0.48 * s)), P(ax + dt * (0.5 * s)), r * 0.9, 16, Color(0.4, 0.45, 0.55), false)
	K.tubo("metal_escuro", P(ax - dt * (0.7 * s)), P(ax - dt * (0.55 * s)), 0.05 * s, 8, esc)
	# buscadora
	var e2 := dt.cross(ld).normalized()
	if e2.y < 0.0:
		e2 = -e2
	K.tubo("pintura", P(ax + e2 * (r + 0.08 * s) + dt * (0.05 * s)), P(ax + e2 * (r + 0.08 * s) + dt * (0.45 * s)), 0.04 * s, 8, esc)

# ---------------------------------------------------------------- laboratório
func _ob_lab() -> void:
	ext = "reboco"
	inn = "reboco_int"
	piso = "ladrilho"
	teto = "reboco_int"
	mold = "pintura"
	c_mold = OB_AZUL
	c_ext = Color(0.95, 0.94, 0.9)
	jan = {"w": 1.5, "h": 1.3, "p": 0.95, "ven": false, "vid": 0}
	b["porta_x"] = 0.0
	casa({"telhado": "laje", "terraco": n > 1, "uso": "escritorio", "placa": ["placas2", 6]})
	var topo := n * AND
	# faixa azul embaixo da laje do telhado (em volta)
	var y0 := topo - 0.55
	var y1 := topo - 0.2
	var o := 0.025
	bx(_w6("pintura"), Vector3(-hw - o, y0, hd - 0.01), Vector3(hw + o, y1, hd + o), false, OB_AZUL)
	bx(_w6("pintura"), Vector3(-hw - o, y0, -hd - o), Vector3(hw + o, y1, -hd + 0.01), false, OB_AZUL)
	bx(_w6("pintura"), Vector3(-hw - o, y0, -hd), Vector3(-hw + 0.01, y1, hd), false, OB_AZUL)
	bx(_w6("pintura"), Vector3(hw - 0.01, y0, -hd), Vector3(hw + o, y1, hd), false, OB_AZUL)
	# marquise na porta da frente
	bx(["concreto", "concreto", "concreto", "concreto", "concreto", "concreto"], Vector3(-1.9, 2.72, hd), Vector3(1.9, 2.86, hd + 1.7), true, Color(0.93, 0.92, 0.89))
	bx(_w6("pintura"), Vector3(-1.94, 2.62, hd + 1.66), Vector3(1.94, 2.9, hd + 1.74), false, OB_AZUL)
	for sg: float in [-1.0, 1.0]:
		K.cilindro("metal", P(Vector3(sg * 1.75, gy, hd + 1.55)), 0.06, 2.72 - gy, 8, Color(0.85, 0.85, 0.84), false)
		_col(Vector3(sg * 1.75 - 0.06, gy, hd + 1.49), Vector3(sg * 1.75 + 0.06, 2.72, hd + 1.61))
	bx(_w6("concreto"), Vector3(-1.9, gy - 1.6, hd), Vector3(1.9, -0.02, hd + 1.7), true, Color(0.78, 0.77, 0.74))
	# terraço: ar-condicionado, estação do tempo, antena e mastro
	if n >= 1:
		for k in 2:
			var c := Vector3(hw - 1.6 - k * 1.5, topo, -hd + 1.2)
			bx(_w6("metal"), c + Vector3(-0.55, 0.0, -0.4), c + Vector3(0.55, 0.85, 0.4), true, Color(0.86, 0.87, 0.86))
			K.cilindro("metal_escuro", P(c + Vector3(0, 0.85, 0)), 0.3, 0.02, 12, Color(0.3, 0.3, 0.32), true)
		# estação meteorológica: mastro, anemômetro de conchas e biruta
		var m := Vector3(hw - 1.2, topo, hd - 1.4)
		K.cilindro("metal", P(m), 0.04, 3.2, 8, Color(0.85, 0.85, 0.85), false)
		K.cilindro("metal", P(m + Vector3(0, 3.2, 0)), 0.05, 0.12, 8, Color(0.3, 0.3, 0.32), true)
		for k in 3:
			var a := TAU * k / 3.0
			var dq := Vector3(cos(a), 0, sin(a))
			K.viga("metal", P(m + Vector3(0, 3.3, 0)), P(m + Vector3(0, 3.3, 0) + dq * 0.28), 0.015, 0.015)
			K.cilindro("plastico", P(m + Vector3(0, 3.25, 0) + dq * 0.3), 0.06, 0.1, 6, Color(0.95, 0.95, 0.95), true)
		K.viga("metal", P(m + Vector3(0, 2.6, 0)), P(m + Vector3(0.55, 2.6, 0)), 0.03, 0.03)
		bx(_w6("plastico"), m + Vector3(0.45, 2.5, -0.06), m + Vector3(0.62, 2.7, 0.06), false, Color(0.95, 0.95, 0.95))
		_col(m + Vector3(-0.05, 0, -0.05), m + Vector3(0.05, 3.2, 0.05))
		# antena de chicote
		K.cilindro("metal", P(Vector3(2.0, topo, -hd + 0.8)), 0.03, 4.5, 6, Color(0.7, 0.7, 0.7), false)

# ---------------------------------------------------------------- peças da torre redonda e da cúpula
## caixa num referencial local qualquer (centro e eixos locais do prédio)
func _ob_cxb(mats, cen: Vector3, bas: Basis, s: Vector3, c := Color.WHITE, colide := false) -> void:
	var xf := T * Transform3D(bas, cen)
	K.caixa(mats, xf, s, c)
	if colide:
		K.col(xf, s)

## quadrilátero com pontos locais e normal local
func _ob_fq(m: String, a: Vector3, q: Vector3, c: Vector3, d: Vector3, nl: Vector3, cor := Color.WHITE) -> void:
	K.face_n(m, P(a), P(q), P(c), P(d), (T.basis * nl).normalized(), cor)

## triângulo com uma normal em cada vértice (mundo)
func _ob_tri_n(nome: String, p0: Vector3, p1: Vector3, p2: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, c := Color.WHITE) -> void:
	var mat: Dictionary = K.MAT[nome]
	var m = K._malha(mat)
	var cc: Color = K._cor(mat, c)
	var k: int = m.v.size()
	for pr in [[p0, n0, u0], [p1, n1, u1], [p2, n2, u2]]:
		m.v.append(pr[0])
		m.n.append(pr[1])
		m.uv.append(pr[2])
		m.uv2.append(mat.uv2)
		m.c.append(cc)
	K._tri(m, k, k + 1, k + 2)

## direção na esfera: azimute f (de +z para +x), elevação t
static func _ob_esf(f: float, t: float) -> Vector3:
	return Vector3(sin(f) * cos(t), sin(t), cos(f) * cos(t))

## Sutherland-Hodgman: parte do polígono convexo com nr·p >= d (Vector2 ou Vector3)
static func _ob_corta(pol: Array, nr, d: float) -> Array:
	var out := []
	var n := pol.size()
	for i in n:
		var a = pol[i]
		var q = pol[(i + 1) % n]
		var da: float = nr.dot(a) - d
		var dq: float = nr.dot(q) - d
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (dq >= 0.0):
			out.append(a + (q - a) * (da / (da - dq)))
	return out

static func _ob_area(pol: Array) -> float:
	var s := 0.0
	for i in pol.size():
		var a: Vector2 = pol[i]
		var q: Vector2 = pol[(i + 1) % pol.size()]
		s += a.x * q.y - q.x * a.y
	return absf(s) * 0.5

## laje redonda (polígono de nl lados com apótema ap; o lado i olha para TAU*i/nl) com topo em yt e espessura e,
## menos buracos retangulares (Rect2 em x, z locais); borda = beirada de fora; colisão = triângulos de cima
func _ob_laje_poli(ap: float, nl: int, yt: float, e: float, buracos: Array, mt: String, mb: String, ct := Color.WHITE, cb := Color.WHITE, borda := false, colide := true) -> void:
	var rvx := ap / cos(PI / nl)
	var pol := []
	for i in nl:
		var a := TAU * (i + 0.5) / nl
		pol.append(Vector2(sin(a) * rvx, cos(a) * rvx))
	var pecas := [pol]
	for h0 in buracos:
		var h := h0 as Rect2
		var novas := []
		for pc in pecas:
			novas.append(_ob_corta(pc, Vector2(0, -1), -h.position.y))
			novas.append(_ob_corta(pc, Vector2(0, 1), h.end.y))
			var meio := _ob_corta(_ob_corta(pc, Vector2(0, 1), h.position.y), Vector2(0, -1), -h.end.y)
			novas.append(_ob_corta(meio, Vector2(-1, 0), -h.position.x))
			novas.append(_ob_corta(meio, Vector2(1, 0), h.end.x))
		pecas = []
		for pc in novas:
			if pc.size() >= 3 and _ob_area(pc) > 0.005:
				pecas.append(pc)
	var yb := yt - e
	for pc in pecas:
		for k in range(1, pc.size() - 1):
			var a: Vector2 = pc[0]
			var q: Vector2 = pc[k]
			var c: Vector2 = pc[k + 1]
			var A := P(Vector3(a.x, yt, a.y))
			var B := P(Vector3(q.x, yt, q.y))
			var C := P(Vector3(c.x, yt, c.y))
			K.tri_w(mt, A, B, C, Vector3.UP, ct)
			K.tri_w(mb, P(Vector3(a.x, yb, a.y)), P(Vector3(q.x, yb, q.y)), P(Vector3(c.x, yb, c.y)), Vector3.DOWN, cb)
			if colide:
				K.col_tri(A, B, C)
	for h0 in buracos:
		var h := h0 as Rect2
		var x0 := h.position.x
		var x1 := h.end.x
		var z0 := h.position.y
		var z1 := h.end.y
		_ob_fq(mb, Vector3(x0, yb, z0), Vector3(x1, yb, z0), Vector3(x1, yt, z0), Vector3(x0, yt, z0), Vector3(0, 0, 1), cb)
		_ob_fq(mb, Vector3(x0, yb, z1), Vector3(x1, yb, z1), Vector3(x1, yt, z1), Vector3(x0, yt, z1), Vector3(0, 0, -1), cb)
		_ob_fq(mb, Vector3(x0, yb, z0), Vector3(x0, yb, z1), Vector3(x0, yt, z1), Vector3(x0, yt, z0), Vector3(1, 0, 0), cb)
		_ob_fq(mb, Vector3(x1, yb, z0), Vector3(x1, yb, z1), Vector3(x1, yt, z1), Vector3(x1, yt, z0), Vector3(-1, 0, 0), cb)
	if borda:
		for i in nl:
			var a0 := TAU * (i - 0.5) / nl
			var a1 := TAU * (i + 0.5) / nl
			var p0 := Vector3(sin(a0) * rvx, 0, cos(a0) * rvx)
			var p1 := Vector3(sin(a1) * rvx, 0, cos(a1) * rvx)
			var nn := Vector3(sin(TAU * i / nl), 0, cos(TAU * i / nl))
			_ob_fq(mb, p0 + Vector3(0, yb, 0), p1 + Vector3(0, yb, 0), p1 + Vector3(0, yt, 0), p0 + Vector3(0, yt, 0), nn, cb)

## lado i da torre de nl lados (o lado i olha para o ângulo TAU*i/nl, de +z para +x), de y0 a y1; ro = apótema de
## fora, ep = espessura; por fora liso (normais de cilindro) e pintado em faixas fx [[y0, y1, material, cor], ...];
## por dentro reto (mi, ci). vaos: [{"u": centro ao longo do lado, "w", "b", "t" (a partir de y0), "tipo": porta | janela | vao}]
func _ob_lado(i: int, nl: int, ro: float, ep: float, y0: float, y1: float, vaos: Array, fx: Array, mi: String, ci: Color) -> void:
	var a := TAU * i / nl
	var nn := Vector3(sin(a), 0.0, cos(a))
	var tt := Vector3(cos(a), 0.0, -sin(a))
	var hwo := ro * tan(PI / nl)
	var lista := vaos.duplicate()
	lista.sort_custom(func(p, q): return float(p.u) < float(q.u))
	var cur := -hwo
	for v in lista:
		var u0 := float(v.u) - float(v.w) * 0.5
		var u1 := float(v.u) + float(v.w) * 0.5
		var yb := y0 + float(v.b)
		var ytp := minf(y0 + float(v.t), y1)
		if u0 > cur + 0.004:
			_ob_lado_peca(a, nn, tt, nl, ro, ep, cur, u0, y0, y1, fx, mi, ci)
		if yb > y0 + 0.004:
			_ob_lado_peca(a, nn, tt, nl, ro, ep, u0, u1, y0, yb, fx, mi, ci)
		if ytp < y1 - 0.004:
			_ob_lado_peca(a, nn, tt, nl, ro, ep, u0, u1, ytp, y1, fx, mi, ci)
		_ob_lado_vao(a, nn, tt, ro, ep, u0, u1, yb, ytp, y0, y1, v, fx)
		cur = u1
	if cur < hwo - 0.004:
		_ob_lado_peca(a, nn, tt, nl, ro, ep, cur, hwo, y0, y1, fx, mi, ci)

func _ob_lado_peca(a: float, nn: Vector3, tt: Vector3, nl: int, ro: float, ep: float, ua: float, ub: float, ya: float, yb: float, fx: Array, mi: String, ci: Color) -> void:
	var tg := tan(PI / nl)
	var hwo := ro * tg
	var ri := ro - ep
	var hwi := ri * tg
	var up := Vector3.UP
	var Tb := T.basis
	var na := (Tb * (nn + tt * (ua / hwo * tg))).normalized()
	var nb := (Tb * (nn + tt * (ub / hwo * tg))).normalized()
	var pa := nn * ro + tt * ua
	var pb := nn * ro + tt * ub
	for f in fx:
		var f0 := maxf(float(f[0]), ya)
		var f1 := minf(float(f[1]), yb)
		if f1 <= f0 + 0.002:
			continue
		var m := String(f[2])
		var t: Vector2 = K.MAT[m].t
		var tx := TAU * ro / maxf(1.0, roundf(TAU * ro / t.x))
		var s0 := (a * ro + ua) / tx
		var s1 := (a * ro + ub) / tx
		K.quad_n(m, [P(pa + up * f0), P(pb + up * f0), P(pb + up * f1), P(pa + up * f1)], [na, nb, nb, na],
			[Vector2(s0, -f0 / t.y), Vector2(s1, -f0 / t.y), Vector2(s1, -f1 / t.y), Vector2(s0, -f1 / t.y)], f[3])
	var ia := -hwi if ua <= -hwo + 0.001 else ua
	var ib := hwi if ub >= hwo - 0.001 else ub
	K.face_n(mi, P(nn * ri + tt * ia + up * ya), P(nn * ri + tt * ib + up * ya), P(nn * ri + tt * ib + up * yb), P(nn * ri + tt * ia + up * yb), (Tb * -nn).normalized(), ci)
	var cen := nn * (ro - ep * 0.5) + tt * ((ua + ub) * 0.5) + up * ((ya + yb) * 0.5)
	K.col(T * Transform3D(Basis(tt, up, nn), cen), Vector3(ub - ua, yb - ya, ep))

func _ob_lado_vao(a: float, nn: Vector3, tt: Vector3, ro: float, ep: float, u0: float, u1: float, yb: float, ytp: float, y0: float, y1: float, v: Dictionary, fx: Array) -> void:
	var tipo := String(v.tipo)
	var ri := ro - ep
	var up := Vector3.UP
	var ym := (yb + ytp) * 0.5
	var m := "reboco"
	var cm := OB_CREME
	for f in fx:
		if float(f[0]) <= ym and ym <= float(f[1]):
			m = String(f[2])
			cm = f[3]
	var o0 := nn * ro + tt * u0
	var o1 := nn * ro + tt * u1
	var i0 := nn * ri + tt * u0
	var i1 := nn * ri + tt * u1
	_ob_fq(m, o0 + up * yb, i0 + up * yb, i0 + up * ytp, o0 + up * ytp, tt, cm)
	_ob_fq(m, i1 + up * yb, o1 + up * yb, o1 + up * ytp, i1 + up * ytp, -tt, cm)
	if yb > y0 + 0.01:
		_ob_fq(m, o0 + up * yb, o1 + up * yb, i1 + up * yb, i0 + up * yb, up, cm)
	if ytp < y1 - 0.01:
		_ob_fq(m, o0 + up * ytp, i0 + up * ytp, i1 + up * ytp, o1 + up * ytp, -up, cm)
	var bas := Basis(tt, up, nn)
	var um := (u0 + u1) * 0.5
	match tipo:
		"janela":
			var sv := ro - ep * 0.4
			K.vidro(P(nn * sv + tt * u0 + up * yb), P(nn * sv + tt * u1 + up * yb), P(nn * sv + tt * u1 + up * ytp), P(nn * sv + tt * u0 + up * ytp), 0)
			conta.vidros += 1
			var fw := 0.06
			var dp := 0.08
			var cf := Color(0.93, 0.93, 0.91)
			_ob_cxb("metal", nn * sv + tt * (u0 + fw * 0.5) + up * ym, bas, Vector3(fw, ytp - yb, dp), cf)
			_ob_cxb("metal", nn * sv + tt * (u1 - fw * 0.5) + up * ym, bas, Vector3(fw, ytp - yb, dp), cf)
			_ob_cxb("metal", nn * sv + tt * um + up * (ytp - fw * 0.5), bas, Vector3(u1 - u0, fw, dp), cf)
			_ob_cxb("metal", nn * sv + tt * um + up * (yb + fw * 0.5), bas, Vector3(u1 - u0, fw, dp), cf)
			_ob_cxb("concreto", nn * (ro + 0.02) + tt * um + up * (yb - 0.035), bas, Vector3(u1 - u0 + 0.14, 0.07, 0.14), Color(0.88, 0.87, 0.84))
		"porta":
			var axl := 0 if absf(sin(a)) < 0.01 else 1
			var hsg := 1.0 if rng.randf() < 0.5 else -1.0
			K.porta(P(nn * (ro - ep * 0.5) + tt * um + up * yb), axw(axl), u1 - u0, hsg, true)
			conta.portas += 1
			var fw := 0.07
			var cf := Color(0.3, 0.32, 0.35)
			_ob_cxb("metal_escuro", nn * (ro - ep * 0.5) + tt * (u0 + fw * 0.5) + up * ym, bas, Vector3(fw, ytp - yb, ep + 0.04), cf)
			_ob_cxb("metal_escuro", nn * (ro - ep * 0.5) + tt * (u1 - fw * 0.5) + up * ym, bas, Vector3(fw, ytp - yb, ep + 0.04), cf)
			_ob_cxb("metal_escuro", nn * (ro - ep * 0.5) + tt * um + up * (ytp - fw * 0.5), bas, Vector3(u1 - u0, fw, ep + 0.04), cf)

## guarda-corpo de p0 a p1 (locais, no nível do piso; pode ser inclinado), altura h
func _ob_guarda(p0: Vector3, p1: Vector3, h := 1.05, colide := true, c := OB_GUARDA, ini := true, fim := true) -> void:
	var dv := p1 - p0
	var L := dv.length()
	if L < 0.05:
		return
	var nps := maxi(1, int(ceil(Vector2(dv.x, dv.z).length() / 1.25)))
	for i in nps + 1:
		if (i == 0 and not ini) or (i == nps and not fim):
			continue
		var q := p0 + dv * (float(i) / nps)
		K.viga("ob_aco", P(q), P(q + Vector3(0, h, 0)), 0.05, 0.05, c)
	K.viga("ob_aco", P(p0 + Vector3(0, h, 0)), P(p1 + Vector3(0, h, 0)), 0.06, 0.05, c)
	K.viga("ob_aco", P(p0 + Vector3(0, h * 0.5, 0)), P(p1 + Vector3(0, h * 0.5, 0)), 0.035, 0.035, c)
	if colide:
		var zz := dv / L
		var xx := Vector3.UP.cross(zz)
		if xx.length() < 0.01:
			return
		xx = xx.normalized()
		var yy := zz.cross(xx).normalized()
		K.col(T * Transform3D(Basis(xx, yy, zz), (p0 + p1) * 0.5 + Vector3(0, h * 0.5, 0)), Vector3(0.06, h, L))

## varanda em volta da torre (de ro até rv, piso em y): laje em anel, faixa na beirada, mãos-francesas e guarda-corpo;
## pula_l = lados sem laje (a sacada fica no lugar), pula_g = lados sem guarda-corpo, sem_mf = lados sem mão-francesa
func _ob_varanda(nl: int, ro: float, rv: float, y: float, pula_l: Array, pula_g: Array, sem_mf: Array, cf: Color, cpiso: Color) -> void:
	var ki := 1.0 / cos(PI / nl)
	var up := Vector3.UP
	for i in nl:
		var a0 := TAU * (i - 0.5) / nl
		var a1 := TAU * (i + 0.5) / nl
		var d0 := Vector3(sin(a0), 0, cos(a0)) * ki
		var d1 := Vector3(sin(a1), 0, cos(a1)) * ki
		var nn := Vector3(sin(TAU * i / nl), 0, cos(TAU * i / nl))
		if not (i in pula_l):
			var i0 := d0 * (ro - 0.05)
			var i1 := d1 * (ro - 0.05)
			var o0 := d0 * rv
			var o1 := d1 * rv
			var f0 := d0 * (rv + 0.04)
			var f1 := d1 * (rv + 0.04)
			_ob_fq("concreto", i0 + up * y, o0 + up * y, o1 + up * y, i1 + up * y, up, cpiso)
			_ob_fq("concreto", i0 + up * (y - 0.18), o0 + up * (y - 0.18), o1 + up * (y - 0.18), i1 + up * (y - 0.18), -up, cpiso * 0.85)
			K.col_quad(P(i0 + up * y), P(o0 + up * y), P(o1 + up * y), P(i1 + up * y))
			_ob_fq("pintura", f0 + up * (y - 0.34), f1 + up * (y - 0.34), f1 + up * (y + 0.06), f0 + up * (y + 0.06), nn, cf)
			_ob_fq("pintura", o0 + up * (y + 0.06), f0 + up * (y + 0.06), f1 + up * (y + 0.06), o1 + up * (y + 0.06), up, cf)
			_ob_fq("pintura", o0 + up * (y - 0.34), o1 + up * (y - 0.34), o1 + up * (y - 0.18), o0 + up * (y - 0.18), -nn, cf * 0.8)
			_ob_fq("pintura", o0 + up * (y - 0.34), f0 + up * (y - 0.34), f1 + up * (y - 0.34), o1 + up * (y - 0.34), -up, cf * 0.7)
			_ob_fq("pintura", o0 + up * y, o1 + up * y, o1 + up * (y + 0.06), o0 + up * (y + 0.06), -nn, cf)
			if i % 2 == 0 and not (i in sem_mf):
				K.viga("metal_escuro", P(nn * ro + up * (y - 1.15)), P(nn * (rv - 0.15) + up * (y - 0.2)), 0.08, 0.1, Color(0.55, 0.56, 0.58))
				K.viga("metal_escuro", P(nn * (ro - 0.02) + up * (y - 0.24)), P(nn * (rv - 0.05) + up * (y - 0.24)), 0.08, 0.12, Color(0.55, 0.56, 0.58))
		if not (i in pula_g):
			_ob_guarda(d0 * (rv - 0.07) + up * y, d1 * (rv - 0.07) + up * y, 1.05, true, OB_GUARDA, true, false)

## escada de aço (degraus de chapa, sem espelho, e duas longarinas) de a0 (embaixo, y0) a a1 (em cima, y1) no eixo ax
## (0 = x local), largura c0..c1; a colisão é a cunha do map.gd (ramps.json)
func _ob_escada_aco(ax: int, a0: float, a1: float, c0: float, c1: float, y0: float, y1: float, cor := Color(0.36, 0.38, 0.4)) -> void:
	var nd := maxi(2, roundi((y1 - y0) / 0.2))
	var run := (a1 - a0) / nd
	var rise := (y1 - y0) / nd
	var cm := (c0 + c1) * 0.5
	for i in nd:
		var s0 := a0 + run * i
		var s1 := a0 + run * (i + 1)
		var top := y0 + rise * (i + 1)
		if ax == 0:
			bx(_w6("metal"), Vector3(s0, top - 0.05, c0 + 0.06), Vector3(s1, top, c1 - 0.06), false, cor * 1.3)
		else:
			bx(_w6("metal"), Vector3(c0 + 0.06, top - 0.05, s0), Vector3(c1 - 0.06, top, s1), false, cor * 1.3)
	for c: float in [c0 + 0.03, c1 - 0.03]:
		var pa := Vector3(a0, y0 - 0.15, c) if ax == 0 else Vector3(c, y0 - 0.15, a0)
		var pb := Vector3(a1, y1 - 0.12, c) if ax == 0 else Vector3(c, y1 - 0.12, a1)
		K.viga("metal_escuro", P(pa), P(pb), 0.06, 0.26, cor)
	var q0 := P(Vector3(a0, y0, c0) if ax == 0 else Vector3(c0, y0, a0))
	var q1 := P(Vector3(a1, y1, c1) if ax == 0 else Vector3(c1, y1, a1))
	var A0 := P(Vector3(a0, y0, cm) if ax == 0 else Vector3(cm, y0, a0))
	var A1 := P(Vector3(a1, y1, cm) if ax == 0 else Vector3(cm, y1, a1))
	var aw := axw(ax)
	K.rampa(minf(q0.x, q1.x), maxf(q0.x, q1.x), minf(q0.z, q1.z), maxf(q0.z, q1.z), aw, A0.x if aw == 0 else A0.z, A1.x if aw == 0 else A1.z, A0.y, A1.y)
	conta.escadas += 1

## anel (cilindro oco) de a até q (locais): raio de fora r1, de dentro r0
func _ob_anel(m: String, a: Vector3, q: Vector3, r1: float, r0: float, seg: int, c: Color, ci := Color(-1, 0, 0)) -> void:
	if ci.r < 0.0:
		ci = c * 0.75
	var d := q - a
	var L := d.length()
	if L < 0.001:
		return
	var z := d / L
	var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	var Tb := T.basis
	var t: Vector2 = K.MAT[m].t
	var nz := (Tb * z).normalized()
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var e0 := x * cos(a0) + y * sin(a0)
		var e1 := x * cos(a1) + y * sin(a1)
		var n0 := (Tb * e0).normalized()
		var n1 := (Tb * e1).normalized()
		var u0 := float(i) / seg * TAU * r1 / t.x
		var u1 := float(i + 1) / seg * TAU * r1 / t.x
		var U := [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, -L / t.y), Vector2(u0, -L / t.y)]
		K.quad_n(m, [P(a + e0 * r1), P(a + e1 * r1), P(q + e1 * r1), P(q + e0 * r1)], [n0, n1, n1, n0], U, c)
		K.quad_n(m, [P(a + e0 * r0), P(a + e1 * r0), P(q + e1 * r0), P(q + e0 * r0)], [-n0, -n1, -n1, -n0], U, ci)
		K.quad(m, P(a + e0 * r0), P(a + e1 * r0), P(a + e1 * r1), P(a + e0 * r1), -nz, Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.1), Vector2(0, 0.1), c)
		K.quad(m, P(q + e0 * r0), P(q + e1 * r0), P(q + e1 * r1), P(q + e0 * r1), nz, Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.1), Vector2(0, 0.1), c)

## telescópio de montagem equatorial alemã em cima da coluna (pc = centro do topo, local): dt = para onde o tubo aponta,
## dp = eixo polar; s = escala (1: espelho de 1,5 m, tubo treliçado de 6 m). Devolve o centro do tubo e os eixos.
func _ob_tele_gem(pc: Vector3, dt: Vector3, dp: Vector3, s: float) -> Dictionary:
	var azul := Color(0.15, 0.3, 0.55)
	var bco := Color(0.93, 0.93, 0.91)
	var esc := Color(0.13, 0.13, 0.14)
	var cin := Color(0.58, 0.59, 0.61)
	var up := Vector3.UP
	var dd := dp.cross(dt).normalized()
	if dd.y < 0.0:
		dd = -dd
	# base (bloco virado para o eixo polar) e as duas chapas que seguram a caixa polar
	var hp := Vector3(dp.x, 0, dp.z).normalized()
	var bb := Basis(up.cross(hp).normalized(), up, hp)
	_ob_cxb("pintura", pc + up * (0.14 * s), bb, Vector3(0.95, 0.28, 1.15) * s, azul, true)
	var hc := pc + up * (0.66 * s)
	for sg: float in [-1.0, 1.0]:
		_ob_cxb("pintura", pc + up * (0.5 * s) + bb.x * (sg * 0.42 * s), bb, Vector3(0.08, 0.66, 0.95) * s, azul)
	# caixa do eixo polar, coroa do motor e tampa
	K.tubo("pintura", P(hc - dp * (0.75 * s)), P(hc + dp * (0.7 * s)), 0.34 * s, 20, azul)
	K.tubo("metal", P(hc - dp * (0.84 * s)), P(hc - dp * (0.72 * s)), 0.47 * s, 24, cin)
	K.tubo("metal_escuro", P(hc + dp * (0.7 * s)), P(hc + dp * (0.77 * s)), 0.39 * s, 20, esc)
	# eixo de declinação (sai do alto da caixa polar)
	var d0 := hc + dp * (0.48 * s)
	K.tubo("pintura", P(d0 - dd * (0.5 * s)), P(d0 + dd * (0.58 * s)), 0.27 * s, 18, azul)
	K.tubo("metal", P(d0 + dd * (0.26 * s)), P(d0 + dd * (0.36 * s)), 0.41 * s, 24, cin)
	# barra e discos do contrapeso
	K.tubo("metal", P(d0 - dd * (0.5 * s)), P(d0 - dd * (2.2 * s)), 0.075 * s, 10, Color(0.75, 0.76, 0.77))
	for k in 3:
		var cw := d0 - dd * ((1.32 + k * 0.21) * s)
		K.tubo("metal_escuro", P(cw + dd * (0.09 * s)), P(cw - dd * (0.09 * s)), 0.42 * s, 20, esc)
	K.tubo("metal", P(d0 - dd * (2.2 * s)), P(d0 - dd * (2.26 * s)), 0.12 * s, 10, cin)
	# sela (chapa entre o eixo e o tubo)
	var e2 := dt.cross(dd).normalized()
	var bt := Basis(dd, e2, dt)
	var sa := d0 + dd * (0.64 * s)
	_ob_cxb("metal_escuro", sa, bt, Vector3(0.1, 0.55, 1.4) * s, cin)
	var O := sa + dd * (0.96 * s)
	var R := 0.86 * s
	# célula do espelho (azul, com anel escuro em cima), instrumento atrás, espelho
	K.tubo("pintura", P(O - dt * (1.55 * s)), P(O - dt * (0.8 * s)), R * 0.98, 28, azul)
	K.tubo("metal_escuro", P(O - dt * (0.8 * s)), P(O - dt * (0.75 * s)), R * 1.0, 28, esc)
	for k in 8:
		var ak := TAU * k / 8.0
		var ev := dd * cos(ak) + e2 * sin(ak)
		_ob_cxb("pintura", O - dt * (1.6 * s) + ev * (R * 0.5), Basis(ev, dt.cross(ev).normalized(), dt), Vector3(R * 0.9, 0.05 * s, 0.1 * s), Color(0.8, 0.8, 0.78))
	K.tubo("metal_escuro", P(O - dt * (1.7 * s)), P(O - dt * (1.55 * s)), 0.32 * s, 16, esc)
	_ob_cxb("pintura", O - dt * (2.02 * s), bt, Vector3(0.64, 0.64, 0.64) * s, Color(0.32, 0.34, 0.38))
	_ob_cxb("pintura", O - dt * (2.02 * s) + dd * (0.33 * s), bt, Vector3(0.04, 0.3, 0.3) * s, Color(0.9, 0.62, 0.12))
	K.tubo("ob_espelho", P(O - dt * (0.76 * s)), P(O - dt * (0.73 * s)), R * 0.84, 28, Color.WHITE, true)
	# seção central (anel)
	_ob_anel("pintura", O - dt * (0.75 * s), O + dt * (0.22 * s), R * 1.03, R * 0.93, 28, bco)
	# treliça (Serrurier): 4 V da seção central até o anel de cima
	var sb := 0.22 * s
	var st := 3.6 * s
	for k in 4:
		var ak := TAU * k / 4.0 + PI * 0.25
		var pb := O + dt * sb + (dd * cos(ak) + e2 * sin(ak)) * (R * 0.96)
		for sg: float in [-1.0, 1.0]:
			var at: float = ak + sg * PI * 0.25
			var pt := O + dt * st + (dd * cos(at) + e2 * sin(at)) * (R * 0.92)
			K.tubo("metal_escuro", P(pb), P(pt), 0.045 * s, 6, esc, false)
	# anel de cima (gaiola do secundário), aranha e espelho secundário
	_ob_anel("pintura", O + dt * st, O + dt * (4.2 * s), R * 0.99, R * 0.91, 28, bco)
	_ob_anel("metal_escuro", O + dt * (st - 0.02 * s), O + dt * (st + 0.1 * s), R * 1.05, R * 0.95, 28, esc)
	var spd := O + dt * (4.0 * s)
	for k in 4:
		var ak := TAU * k / 4.0
		var ev := dd * cos(ak) + e2 * sin(ak)
		_ob_cxb("metal_escuro", spd + ev * (R * 0.47), Basis(ev, dt.cross(ev).normalized(), dt), Vector3(R * 0.86, 0.025 * s, 0.16 * s), esc)
	K.tubo("metal_escuro", P(O + dt * (3.72 * s)), P(O + dt * (4.1 * s)), 0.24 * s, 14, esc)
	K.tubo("ob_espelho", P(O + dt * (3.69 * s)), P(O + dt * (3.72 * s)), 0.21 * s, 14, Color.WHITE)
	# buscadora em cima do tubo
	var cima := e2 if e2.y >= 0.0 else -e2
	var fd := O + cima * (R + 0.2 * s)
	K.tubo("pintura", P(fd + dt * (0.3 * s)), P(fd + dt * (1.6 * s)), 0.1 * s, 12, bco)
	for k in 2:
		var q := fd + dt * ((0.55 + k * 0.7) * s)
		K.viga("metal_escuro", P(q - cima * (0.2 * s)), P(q - cima * (0.06 * s)), 0.04 * s, 0.04 * s)
	# colisão grossa (tubo, caixa polar, contrapesos)
	K.col(T * Transform3D(bt, O + dt * (1.2 * s)), Vector3(2.0 * R, 2.0 * R, 6.0 * s))
	var zp := dp
	var xp := up.cross(zp).normalized()
	K.col(T * Transform3D(Basis(xp, zp.cross(xp).normalized(), zp), hc), Vector3(0.8, 0.8, 1.6) * s)
	var xd := up.cross(dd).normalized() if absf(dd.y) < 0.95 else Vector3.RIGHT
	K.col(T * Transform3D(Basis(xd, dd.cross(xd).normalized(), dd), d0 - dd * (1.4 * s)), Vector3(0.84, 0.84, 1.8) * s)
	return {"O": O, "dt": dt, "dd": dd, "e2": e2, "R": R}

## cúpula com a fenda aberta. Referencial da cúpula: centro da esfera em c (local), girado de psi; a fenda olha para +z.
## Esfera de raio rd com saia de altura hs embaixo; fenda de largura lf do pé até beta1 (passa do zênite); nf x nt
## painéis (gomos); ec = espessura; nerv = nervuras por fora (e por dentro, nas malhas de dentro); wg, hg = arcos da fenda.
## As duas portas da fenda ficam abertas para os lados (correm por cima da casca, paralelas à fenda).
func _ob_domo(c: Vector3, rd: float, hs: float, psi: float, lf: float, beta1: float, nf: int, nt: int, ec: float, cor: Color, cin: Color, nerv: int, wg := 0.24, hg := 0.3) -> void:
	var W := T * Transform3D(Basis(Vector3.UP, psi), c)
	var WB := W.basis.orthonormalized()
	var hw := lf * 0.5
	var nb := Vector3(0, -cos(beta1), sin(beta1))
	var reg := [[[Vector3(1, 0, 0), hw / rd]], [[Vector3(-1, 0, 0), hw / rd]],
		[[Vector3(1, 0, 0), -hw / rd], [Vector3(-1, 0, 0), -hw / rd], [-nb, 0.0]]]
	var al: String = K.alvo
	K.alvo = "pred"
	# ---- casca (por fora e por dentro), sem a fenda
	for j in nt:
		var t0 := PI * 0.5 * j / nt
		var t1 := PI * 0.5 * (j + 1) / nt
		for i in nf:
			var f0 := TAU * i / nf
			var f1 := TAU * (i + 1) / nf
			var q := [_ob_esf(f0, t0), _ob_esf(f1, t0), _ob_esf(f1, t1)]
			if j < nt - 1:
				q.append(_ob_esf(f0, t1))
			var tom := cor if i % 2 == 0 else cor * Color(0.965, 0.965, 0.97)
			for rg in reg:
				var pol := q
				for pl in rg:
					pol = _ob_corta(pol, pl[0], float(pl[1]))
					if pol.size() < 3:
						break
				if pol.size() < 3:
					continue
				_ob_leque_esf(W, WB, pol, rd, true, tom, f0)
				_ob_leque_esf(W, WB, pol, rd - ec, false, cin, f0)
	# ---- saia, anel do pé da esfera e pingadeira
	var cw := P(c)
	var ur := roundf(TAU * rd / 2.0)
	K.torno("ob_domo", cw, [Vector2(rd, -hs), Vector2(rd, 0.0)], nf, cor * 0.97, Vector3.ONE, false, ur)
	K.torno("ob_domo", cw, [Vector2(rd - ec, -hs), Vector2(rd - ec, 0.0)], nf, cin, Vector3.ONE, true, ur)
	K.torno("ob_domo", cw, [Vector2(rd - 0.01, -0.07), Vector2(rd + 0.07, -0.07), Vector2(rd + 0.07, 0.07), Vector2(rd - 0.01, 0.11)], nf, cor * 0.9, Vector3.ONE, false, ur)
	K.torno("ob_domo", cw, [Vector2(rd - 0.01, -hs - 0.04), Vector2(rd + 0.06, -hs - 0.04), Vector2(rd + 0.06, -hs + 0.08), Vector2(rd - 0.01, -hs + 0.1)], nf, cor * 0.88, Vector3.ONE, false, ur)
	# ---- nervuras dos gomos por fora (param nos arcos da fenda)
	var hwm := hw + wg + 0.02
	for k in nerv:
		_ob_nervura(W, WB, TAU * k / nerv, rd, hwm, nb, 0.1, 0.07, cor * 0.95, true)
	# ---- arcos da fenda, travessa do fim da fenda
	var cg := cor * Color(0.9, 0.9, 0.92)
	for sg: float in [-1.0, 1.0]:
		var xs: float = sg * (hw + wg * 0.5)
		var rho := sqrt(rd * rd - xs * xs)
		_ob_arco(W, WB, xs, wg, rho - ec - 0.05, rho + hg, 0.0, beta1, 16, cg)
	var xh := Vector3(1, 0, 0)
	var yh := Vector3(0, sin(beta1), cos(beta1))
	var rm := (rd - ec - 0.05 + rd + hg) * 0.5
	K.caixa("ob_domo", W * Transform3D(Basis(xh, yh, xh.cross(yh)), yh * rm), Vector3(2.0 * (hw + wg), hg + ec + 0.05, 0.34), cg)
	K.caixa("ob_domo", W * Transform3D(Basis(xh, Vector3.UP, Vector3(0, 0, 1)), Vector3(0, 0.02, rd + 0.02)), Vector3(2.0 * (hw + wg), 0.2, 0.3), cg)
	# ---- portas da fenda abertas (uma de cada lado, ao lado dos arcos, correndo por cima da casca)
	var rl := rd + hg * 0.8
	var el := rl - rd + 0.03
	var wl := hw + 0.3
	for sg: float in [-1.0, 1.0]:
		var ga := asin(clampf((hw + wg + 0.08) / rl, 0.0, 1.0))
		var gb := asin(clampf((hw + wg + 0.08 + wl) / rl, 0.0, 1.0))
		_ob_porta_fenda(W, WB, sg, ga, gb, rl, el, beta1, cor * Color(0.985, 0.985, 0.99), cin)
	# ---- colisão grossa (sem a fenda) e da saia
	for j in 4:
		var t0 := PI * 0.5 * j / 4.0
		var t1 := PI * 0.5 * (j + 1) / 4.0
		for i in 16:
			var f0 := TAU * i / 16.0
			var f1 := TAU * (i + 1) / 16.0
			var q := [_ob_esf(f0, t0), _ob_esf(f1, t0), _ob_esf(f1, t1)]
			if j < 3:
				q.append(_ob_esf(f0, t1))
			for rg in reg:
				var pol := q
				for pl in rg:
					pol = _ob_corta(pol, pl[0], float(pl[1]))
					if pol.size() < 3:
						break
				if pol.size() < 3:
					continue
				for kk in range(1, pol.size() - 1):
					K.col_tri(W * ((pol[0] as Vector3).normalized() * rd), W * ((pol[kk] as Vector3).normalized() * rd), W * ((pol[kk + 1] as Vector3).normalized() * rd))
	for i in 16:
		var d0 := _ob_esf(TAU * i / 16.0, 0.0) * rd
		var d1 := _ob_esf(TAU * (i + 1) / 16.0, 0.0) * rd
		K.col_quad(W * (d0 + Vector3(0, -hs, 0)), W * (d1 + Vector3(0, -hs, 0)), W * d1, W * d0)
	# ---- por dentro: nervuras (malhas de dentro)
	K.alvo = "inte"
	for k in nerv:
		_ob_nervura(W, WB, TAU * (k + 0.5) / nerv, rd - ec, hwm, nb, 0.12, 0.16, cin * 0.75, false)
	K.alvo = al

## leque de triângulos de um polígono (direções no referencial da cúpula) projetado na esfera de raio r
func _ob_leque_esf(W: Transform3D, WB: Basis, pol: Array, r: float, fora: bool, c: Color, f0: float) -> void:
	var t: Vector2 = K.MAT["ob_domo"].t
	var PP := []
	var NN := []
	var UU := []
	var sg := 1.0 if fora else -1.0
	for q in pol:
		var dn := (q as Vector3).normalized()
		PP.append(W * (dn * r))
		NN.append((WB * dn) * sg)
		var ph := atan2(dn.x, dn.z)
		while ph < f0 - PI:
			ph += TAU
		while ph > f0 + PI:
			ph -= TAU
		UU.append(Vector2(ph * r / t.x, -asin(clampf(dn.y, -1.0, 1.0)) * r / t.y))
	for k in range(1, pol.size() - 1):
		_ob_tri_n("ob_domo", PP[0], PP[k], PP[k + 1], NN[0], NN[k], NN[k + 1], UU[0], UU[k], UU[k + 1], c)

## está na fenda (ou em cima dos arcos / da travessa)?
static func _ob_fendado(p: Vector3, hwm: float, nb: Vector3) -> bool:
	return absf(p.x) < hwm and nb.dot(p) > -0.24

## nervura de um meridiano (azimute f) do pé até a fenda; por fora (fora) ou por dentro
func _ob_nervura(W: Transform3D, WB: Basis, f: float, rd: float, hwm: float, nb: Vector3, lw: float, lh: float, c: Color, fora: bool) -> void:
	var ts := []
	var n := 14
	for j in n + 1:
		var t := PI * 0.5 * j / n
		if _ob_fendado(_ob_esf(f, t) * rd, hwm, nb):
			if j == 0:
				return
			var lo := PI * 0.5 * (j - 1) / n
			var hi := t
			for it in 6:
				var md := (lo + hi) * 0.5
				if _ob_fendado(_ob_esf(f, md) * rd, hwm, nb):
					hi = md
				else:
					lo = md
			if lo > float(ts[ts.size() - 1]) + 0.01:
				ts.append(lo)
			break
		ts.append(t)
	if ts.size() < 2:
		return
	var sg := 1.0 if fora else -1.0
	var sd := Vector3(cos(f), 0, -sin(f)) * (lw * 0.5)
	var sdw := (WB * Vector3(cos(f), 0, -sin(f))).normalized()
	var t2: Vector2 = K.MAT["ob_domo"].t
	for k in ts.size() - 1:
		var d0 := _ob_esf(f, ts[k])
		var d1 := _ob_esf(f, ts[k + 1])
		var b0 := d0 * rd
		var b1 := d1 * rd
		var h0 := d0 * (rd + sg * lh)
		var h1 := d1 * (rd + sg * lh)
		var n0 := (WB * d0) * sg
		var n1 := (WB * d1) * sg
		var v0 := -float(ts[k]) * rd / t2.y
		var v1 := -float(ts[k + 1]) * rd / t2.y
		K.quad_n("ob_domo", [W * (h0 - sd), W * (h0 + sd), W * (h1 + sd), W * (h1 - sd)], [n0, n0, n1, n1], [Vector2(0, v0), Vector2(0.05, v0), Vector2(0.05, v1), Vector2(0, v1)], c)
		K.quad("ob_domo", W * (b0 - sd), W * (h0 - sd), W * (h1 - sd), W * (b1 - sd), -sdw, Vector2(0, v0), Vector2(0.03, v0), Vector2(0.03, v1), Vector2(0, v1), c * 0.92)
		K.quad("ob_domo", W * (b0 + sd), W * (h0 + sd), W * (h1 + sd), W * (b1 + sd), sdw, Vector2(0, v0), Vector2(0.03, v0), Vector2(0.03, v1), Vector2(0, v1), c * 0.92)
	# ponta (encosta no arco da fenda)
	var de := _ob_esf(f, ts[ts.size() - 1])
	var te := _ob_esf(f, float(ts[ts.size() - 1]) + 0.01) - de
	K.face_n("ob_domo", W * (de * rd - sd), W * (de * rd + sd), W * (de * (rd + sg * lh) + sd), W * (de * (rd + sg * lh) - sd), (WB * te).normalized(), c * 0.9)

## arco da fenda: viga curva em x = xs (largura wg), entre os raios r0 e r1 (do eixo x), de b0 a b1
func _ob_arco(W: Transform3D, WB: Basis, xs: float, wg: float, r0: float, r1: float, b0: float, b1: float, nk: int, c: Color) -> void:
	var xa := xs - wg * 0.5
	var xb2 := xs + wg * 0.5
	var nx := (WB * Vector3(1, 0, 0)).normalized()
	for k in nk:
		var a0 := lerpf(b0, b1, float(k) / nk)
		var a1 := lerpf(b0, b1, float(k + 1) / nk)
		var e0 := Vector3(0, sin(a0), cos(a0))
		var e1 := Vector3(0, sin(a1), cos(a1))
		var n0 := (WB * e0).normalized()
		var n1 := (WB * e1).normalized()
		var U := [Vector2(0, a0), Vector2(0.1, a0), Vector2(0.1, a1), Vector2(0, a1)]
		K.quad_n("ob_domo", [W * (Vector3(xa, 0, 0) + e0 * r1), W * (Vector3(xb2, 0, 0) + e0 * r1), W * (Vector3(xb2, 0, 0) + e1 * r1), W * (Vector3(xa, 0, 0) + e1 * r1)], [n0, n0, n1, n1], U, c)
		K.quad_n("ob_domo", [W * (Vector3(xa, 0, 0) + e0 * r0), W * (Vector3(xb2, 0, 0) + e0 * r0), W * (Vector3(xb2, 0, 0) + e1 * r0), W * (Vector3(xa, 0, 0) + e1 * r0)], [-n0, -n0, -n1, -n1], U, c * 0.7)
		K.quad("ob_domo", W * (Vector3(xa, 0, 0) + e0 * r0), W * (Vector3(xa, 0, 0) + e0 * r1), W * (Vector3(xa, 0, 0) + e1 * r1), W * (Vector3(xa, 0, 0) + e1 * r0), -nx, U[0], U[1], U[2], U[3], c * 0.85)
		K.quad("ob_domo", W * (Vector3(xb2, 0, 0) + e0 * r0), W * (Vector3(xb2, 0, 0) + e0 * r1), W * (Vector3(xb2, 0, 0) + e1 * r1), W * (Vector3(xb2, 0, 0) + e1 * r0), nx, U[0], U[1], U[2], U[3], c * 0.85)

## uma porta da fenda aberta: casca entre os ângulos ga e gb (para o lado sg), raio rl, espessura el, de 0 a beta1
func _ob_porta_fenda(W: Transform3D, WB: Basis, sg: float, ga: float, gb: float, rl: float, el: float, beta1: float, c: Color, cin: Color) -> void:
	var nbk := 14
	var ngk := 3
	var t: Vector2 = K.MAT["ob_domo"].t
	for k in nbk:
		var b0 := beta1 * k / nbk
		var b1 := beta1 * (k + 1) / nbk
		for g in ngk:
			var g0 := lerpf(ga, gb, float(g) / ngk)
			var g1 := lerpf(ga, gb, float(g + 1) / ngk)
			var D := [_ob_fl(sg, b0, g0), _ob_fl(sg, b0, g1), _ob_fl(sg, b1, g1), _ob_fl(sg, b1, g0)]
			var N := []
			for dq in D:
				N.append((WB * dq).normalized())
			var U := [Vector2(g0 * rl / t.x, -b0 * rl / t.y), Vector2(g1 * rl / t.x, -b0 * rl / t.y), Vector2(g1 * rl / t.x, -b1 * rl / t.y), Vector2(g0 * rl / t.x, -b1 * rl / t.y)]
			K.quad_n("ob_domo", [W * (D[0] * rl), W * (D[1] * rl), W * (D[2] * rl), W * (D[3] * rl)], N, U, c)
			K.quad_n("ob_domo", [W * (D[0] * (rl - el)), W * (D[1] * (rl - el)), W * (D[2] * (rl - el)), W * (D[3] * (rl - el))], [-N[0], -N[1], -N[2], -N[3]], U, cin)
		# beiradas compridas (lado da fenda e lado de fora)
		for gg: float in [ga, gb]:
			var e0 := _ob_fl(sg, b0, gg)
			var e1 := _ob_fl(sg, b1, gg)
			var nl := (WB * Vector3(sg * cos(gg), -sin(gg) * sin((b0 + b1) * 0.5), -sin(gg) * cos((b0 + b1) * 0.5))).normalized()
			if gg == ga:
				nl = -nl
			K.face_n("ob_domo", W * (e0 * (rl - el)), W * (e0 * rl), W * (e1 * rl), W * (e1 * (rl - el)), nl, c * 0.85)
	# pontas (embaixo e em cima) e trilho/roldanas embaixo
	for bb: float in [0.0, beta1]:
		var nl := (WB * Vector3(0, -cos(bb), sin(bb))).normalized() * (-1.0 if bb == 0.0 else 1.0)
		var e0 := _ob_fl(sg, bb, ga)
		var e1 := _ob_fl(sg, bb, gb)
		K.face_n("ob_domo", W * (e0 * (rl - el)), W * (e1 * (rl - el)), W * (e1 * rl), W * (e0 * rl), nl, c * 0.85)


static func _ob_fl(sg: float, bt: float, g: float) -> Vector3:
	return Vector3(sg * sin(g), cos(g) * sin(bt), cos(g) * cos(bt))
