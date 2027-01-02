## PARAQUEDAS DE CARGA do airdrop (o da caixa; o do jogador é o chute.gd): velame redondo de 16 gomos estufados
## (amarelo-sinal e azul-grafite alternados, costuras mais escuras), bainha recortada em arcos com faixa branca, respiro
## no topo com aro branco, 16 linhas de suspensão (uma por costura) até o ponto de encontro 1,6 m acima da caixa e dali
## 4 fitas (risers) até as manilhas dos cantos da caixa.
## As malhas são montadas uma vez (static) e o pano mexe no shader (assets/vehicles/drop_chute.gdshader):
##  - guardado (state 0, caindo livre): update(dt, top) já mostra o pacote de lona em cima da caixa com as 4 fitas
##    curtas até as manilhas (o velame nem desenha);
##  - open(): o pacote some e o ponto de encontro sobe dele; o velame sai como uma vela comprida e estreita, o topo
##    enche primeiro e o ar desce até a bainha, que tremula; passa um pouco do tamanho e volta (tranco). Cheio em ~1,4 s;
##  - update(dt, top): top = engate da caixa NO MUNDO (origem no centro do topo da caixa, base = giro + balanço). O
##    velame segue com atraso de mola o balanço da caixa (e balança um pouco sozinho); respira e a bainha ondula (no
##    shader). As 4 fitas terminam exatamente nas manilhas (±0,60; 0; ±0,45) de top;
##  - collapse(chão, vento): a caixa pousou (vale o último top: pode estar deitada na rampa). O velame murcha, tomba a
##    favor do vento e deita mole no chão, longe da caixa e das tampas (2,5 s); as linhas nunca somem: ficam frouxas e
##    deitam no chão em curvas leves entre a bainha e o ponto de encontro. O encontro vai para o lado curto a favor do
##    vento (onde não há tampa) e desce; as fitas ficam retas da manilha até ele enquanto ele está no ar, dobram só
##    encostadas na beirada da tampa e, com ele no chão, assentam rente à parede do lado curto e vão pelo chão. As 2 do
##    lado curto oposto nunca cruzam a abertura (a caixa pode abrir com elas ali): escorregam para a moldura do lado
##    comprido, passam por cima da argola da outra manilha e descem pela quina. Fica no chão 3 s, afunda (1,5 s) e se
##    apaga sozinho (queue_free). O chão é o plano da base da caixa (a normal dela).
## Leve no celular: 2 ShaderMaterial por paraquedas (2 draw calls: velame e linhas); velame com 1.408 triângulos (faz
## sombra, não recebe: sem listras; drop_chute.gdshader) e linhas + fitas + pacote com 236 (recebem sombra, não fazem;
## drop_chute_linhas.gdshader); _process só ligado murchando; caindo, só a posição e as manilhas (1 parâmetro) vão por
## quadro.
extends Node3D

const SHADER := preload("res://assets/vehicles/drop_chute.gdshader")
const SHADER_L := preload("res://assets/vehicles/drop_chute_linhas.gdshader")
const NG := 16                 # gomos
const NC := 4                  # colunas por gomo (o estufado)
const NR := 10                 # fileiras da bainha ao respiro
const R_MAX := 3.6             # raio máximo do velame (diâmetro 7,2 m)
const PHI0 := -0.3             # a bainha fica um pouco abaixo do "equador" da cúpula (as linhas puxam para dentro)
const DOME_H := 2.4            # altura da cúpula (da bainha ao topo)
const HEM_Y := 4.9             # altura da bainha (nas costuras) acima do ponto de encontro das linhas
const VENT_R := 0.36           # raio do respiro
const LOBE := 0.035            # quanto o gomo estufa entre as costuras (fração do raio)
const SCALLOP := 0.2           # arco da bainha entre duas linhas (m)
const RISER_H := 1.6           # ponto de encontro das linhas acima do topo da caixa
const LINE_SEG := 4            # (antigo: pedaços de cada linha de suspensão; agora são SEG_LINHA)
const SEG_LINHA := 5           # pedaços de cada linha de suspensão (frouxas murchando, curvas leves no chão)
## manilhas no topo da caixa (espaço de top)
const MANILHAS := [Vector3(0.6, 0.0, 0.45), Vector3(-0.6, 0.0, 0.45), Vector3(-0.6, 0.0, -0.45), Vector3(0.6, 0.0, -0.45)]
## a caixa no espaço de top: altura das manilhas acima do chão, a tampa, a beirada (meia caixa vista de cima, x e z,
## com 1 cm de folga: as fitas dobram nela e descem 1,5 cm fora da parede) e o pacote guardado (x, y, z)
const ALT_ENGATE := 1.02
const TAMPA_Y := -0.045
const BEIRA := Vector2(0.66, 0.51)
const PACOTE := Vector3(0.45, 0.22, 0.35)
## tempos (s)
const T_SAI := 0.18            # a vela sai do pacote
const T_VELA := 0.25           # começa a encher
const T_PICO := 1.05           # abriu de vez e passou do tamanho (o tranco)
const T_CHEIO := 1.9           # o tranco acabou: uOpen fica em 1 e para de ir ao material
const T_MURCHA := 2.5          # do pouso até deitar no chão
const T_CHAO := 3.0            # deitado no chão
const T_SOME := 1.5            # afundando
const TRANCO := 1.12           # quanto passa do tamanho no tranco
## nomes prontos dos parâmetros (texto viraria nome novo a cada chamada)
const U_OPEN := &"uOpen"
const U_DOWN := &"uDown"
const U_GROUND := &"uGround"
const U_LINEW := &"uLineW"
const U_RIS := &"uRis"
const U_PX := &"uPx"
const U_P := [&"uP1", &"uP2", &"uP3", &"uP4", &"uP5", &"uP6", &"uP7"]
const U_WALL := &"uWall"
const U_CONF := &"uConf"
const U_PACK := &"uPack"
const CHAO_LONGE := Vector4(0.0, 1.0, 0.0, -1000.0)

static var _mv: ArrayMesh = null     # velame (montado uma vez para todos)
static var _ml: ArrayMesh = null     # linhas (e o pacote)
static var _arc := 0.0               # comprimento do gomo (bainha -> respiro)

var state := 0                 # 0 guardado, 1 aberto/abrindo, 2 murchando
var mat_v: ShaderMaterial      # velame
var mat_l: ShaderMaterial      # linhas e pacote
var _mi_v: MeshInstance3D
var _mi_l: MeshInstance3D
var _t := 0.0
var _ot := 0.0                 # tempo desde open()
var _cheio := false
var _seed := 0.0
var _up := Vector3.UP          # eixo do velame (mola atrás do balanço da caixa)
var _upv := Vector3.ZERO
var _top := Transform3D.IDENTITY
var _posto := false            # já recebeu um top (antes disso fica escondido)
var _mola := false             # aberto: a mola do eixo já começou (o primeiro update depois do open)
var _sai := 1.0                # 0..1 o ponto de encontro saindo do pacote
var _ct := 0.0                 # murchando: tempo desde o pouso
var _gy := 0.0
var _gn := Vector3.UP          # chão: normal e um ponto (embaixo do meio da caixa)
var _gp := Vector3.ZERO
var _cw0 := Vector3.ZERO       # ponto de encontro no pouso (mundo)
var _cf := Vector3.ZERO        # ponto de encontro deitado no chão (espaço de top), além do lado curto a favor do vento
var _q0 := Quaternion.IDENTITY
var _q1 := Quaternion.IDENTITY
var _p0 := Vector3.ZERO
var _p1 := Vector3.ZERO
var _fase := 0                 # murchando: 0 caindo, 1 no chão, 2 afundando

func _init() -> void:
	_monta()
	_seed = randf() * 10.0
	mat_v = _material(false)
	mat_l = _material(true)
	mat_v.set_shader_parameter(&"uSeed", _seed)
	mat_l.set_shader_parameter(&"uSeed", _seed)
	mat_l.set_shader_parameter(U_PACK, 1.0)
	_mi_v = MeshInstance3D.new()
	_mi_v.name = "Velame"
	_mi_v.mesh = _mv
	_mi_v.material_override = mat_v
	_mi_v.extra_cull_margin = 3.0          # o shader mexe nos vértices: não some da tela antes da hora
	_mi_v.visible = false                  # guardado: só o pacote
	add_child(_mi_v)
	_mi_l = MeshInstance3D.new()
	_mi_l.name = "Linhas"
	_mi_l.mesh = _ml
	_mi_l.material_override = mat_l
	_mi_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi_l.extra_cull_margin = 3.0
	add_child(_mi_l)
	visible = false
	set_process(false)          # só anima sozinho murchando (collapse liga)

## os materiais (velame e linhas, mesmo shader) para o aquecimento montar o shader na tela de carregamento; a malha
## também fica pronta aqui (no aquecimento o material é desenhado num quadradinho: "live" desligado não mexe nele)
static func aquecer_mats() -> Array:
	_monta()
	var out: Array = []
	for linhas in [false, true]:
		var m := _material(linhas)
		m.set_shader_parameter(&"live", false)
		out.append(m)
	return out

static func _material(linhas: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_L if linhas else SHADER
	m.set_shader_parameter(&"hem_r", R_MAX * cos(PHI0))
	m.set_shader_parameter(&"hem_y", HEM_Y)
	m.set_shader_parameter(&"arc", _arc)
	return m

## começa a abrir (a caixa já está caindo); o giro vem do top em update()
func open(_yaw := 0.0) -> void:
	if state == 2:
		return
	state = 1
	_ot = 0.0
	_cheio = false
	_mola = false
	_sai = 0.0
	_fase = 0
	for m in [mat_v, mat_l]:
		(m as ShaderMaterial).set_shader_parameter(U_OPEN, -1.0)
		(m as ShaderMaterial).set_shader_parameter(U_DOWN, 0.0)
		(m as ShaderMaterial).set_shader_parameter(U_GROUND, CHAO_LONGE)
	mat_l.set_shader_parameter(U_LINEW, 1.0)
	mat_l.set_shader_parameter(U_PACK, 0.0)
	_mi_v.visible = true
	_mi_l.visible = true
	_pixel()
	if not _posto:
		visible = false         # aparece no primeiro update (já no lugar)

## largura mínima das linhas (~1 pixel da tela 3D): de longe elas não viram pontilhado tremendo
func _pixel() -> void:
	var vp := get_viewport() if is_inside_tree() else null
	if vp == null:
		return
	var h := vp.get_visible_rect().size.y * clampf(vp.scaling_3d_scale, 0.25, 2.0)
	mat_l.set_shader_parameter(U_PX, 1.0 / maxf(h, 120.0))

## a cada quadro desde que a caixa sai do avião: top = engate da caixa no mundo (origem no centro do topo, base = giro
## + balanço). Guardado só põe o pacote no lugar
func update(dt: float, top: Transform3D) -> void:
	if state == 2 or not is_inside_tree():
		return
	_top = top
	var cu := top.basis.y.normalized()
	if state == 0:
		global_transform = Transform3D(top.basis.orthonormalized(), top.origin + cu * RISER_H)
		_manilhas()
		if not _posto:
			_posto = true
			_pixel()
			visible = true
		return
	var h := minf(dt, 0.05)
	_t += dt
	if not _cheio:
		_ot += dt
		var o := _abre(_ot)
		_cheio = _ot >= T_CHEIO
		if _cheio:
			o = 1.0
		mat_v.set_shader_parameter(U_OPEN, o)
		mat_l.set_shader_parameter(U_OPEN, o)
	# eixo do velame: mola atrás do balanço da caixa (um pouco mais solto que ela) e um balanço próprio bem pequeno
	var sw := Vector3(sin(_t * 0.83 + _seed), 0.0, cos(_t * 0.61 + _seed * 1.7)) * 0.025
	var alvo := (Vector3.UP + (cu - Vector3.UP) * 1.1 + sw).normalized()
	if not _mola:
		_up = alvo
		_upv = Vector3.ZERO
	_upv += ((alvo - _up) * 9.0 - _upv * 4.2) * h
	_up = (_up + _upv * h).normalized()
	var fw := top.basis.z - _up * top.basis.z.dot(_up)
	if fw.length_squared() < 1e-6:
		fw = Vector3.FORWARD - _up * Vector3.FORWARD.dot(_up)
	fw = fw.normalized()
	var b := Basis(_up.cross(fw), _up, fw) * Basis(Vector3.UP, 0.08 * sin(_t * 0.37 + _seed))   # gira devagar
	global_transform = Transform3D(b, top.origin + cu * RISER_H)
	_manilhas()
	if _sai < 1.0:
		# saindo do pacote: o ponto de encontro das linhas sobe da boca do pacote até o lugar dele
		_sai = clampf(_ot / T_SAI, 0.0, 1.0)
		var bo := global_transform.affine_inverse() * (top * Vector3(0.0, TAMPA_Y + PACOTE.y, 0.0))
		var c := bo.lerp(Vector3.ZERO, _sai)
		mat_l.set_shader_parameter(U_CONF, Vector4(c.x, c.y, c.z, 0.0))
	_mola = true
	if not _posto:
		_posto = true
		visible = true

## a caixa tocou o chão: murcha, tomba para o lado do vento (wind: horizontal, normalizado) e deita longe da caixa
func collapse(ground_y := 0.0, wind := Vector3.ZERO) -> void:
	if state == 2:
		return
	if state != 1 or not _mola or not is_inside_tree():
		queue_free()            # nunca chegou a abrir: não há o que murchar
		return
	state = 2
	_ct = 0.0
	_fase = 0
	_cheio = true
	_gy = ground_y
	var tb := _top.basis.orthonormalized()
	var cu := tb.y
	# o chão: a caixa assentou na rampa, a normal dela é a do chão ali (o plano passa embaixo do meio dela)
	_gn = cu if cu.angle_to(Vector3.UP) < 0.45 else Vector3.UP
	_gp = _top.origin - cu * ALT_ENGATE
	_gp.y = ground_y
	var g0 := global_transform
	var w := wind - _gn * wind.dot(_gn)
	if w.length_squared() < 1e-4:
		w = g0.basis.x - _gn * g0.basis.x.dot(_gn)
	w = w.normalized() if w.length_squared() > 1e-6 else Vector3.RIGHT
	# no espaço da caixa: o encontro deita além do lado curto a favor do vento (as tampas abrem nos compridos), sem
	# sair da faixa da caixa (as fitas saem todas pela beirada desse lado)
	var wl := tb.transposed() * w
	_cf = Vector3(1.1 if wl.x >= 0.0 else -1.1, -ALT_ENGATE + 0.015, clampf(wl.z * 0.5, -0.3, 0.3))
	_cw0 = g0.origin
	_p0 = g0.origin
	_q0 = g0.basis.get_rotation_quaternion()
	_p1 = _gp + w * 2.2 + _gn * 0.12
	# deitado: o eixo do velame quase rente ao chão, para o lado do vento (o giro em volta do eixo continua o de agora)
	var fz := g0.basis.z - _gn * g0.basis.z.dot(_gn)
	fz = fz.normalized() if fz.length_squared() > 1e-6 else _gn.cross(w).normalized()
	var yb := Basis(_gn.cross(fz), _gn, fz)
	_q1 = (Basis(_gn.cross(w).normalized(), 1.42) * yb).get_rotation_quaternion()
	set_process(true)

## murchando (depois do pouso): anima sozinho e no fim se apaga
func _process(dt: float) -> void:
	if state != 2:
		set_process(false)
		return
	_ct += dt
	if _ct < T_MURCHA:
		var x := _ct / T_MURCHA
		var y := clampf((x - 0.1) / 0.75, 0.0, 1.0)
		var tb := y * y * (3.0 - 2.0 * y)              # tomba devagar, acelera e assenta
		global_transform = Transform3D(Basis(_q0.slerp(_q1, tb)), _p0.lerp(_p1, smoothstep(0.1, 0.9, x)))
		mat_v.set_shader_parameter(U_DOWN, x)
		mat_l.set_shader_parameter(U_DOWN, x)
		_chao(0.0)
		_fitas(x, 0.0)
	elif _ct < T_MURCHA + T_CHAO:
		if _fase == 0:
			_fase = 1
			global_transform = Transform3D(Basis(_q1), _p1)
			mat_v.set_shader_parameter(U_DOWN, 1.0)
			mat_l.set_shader_parameter(U_DOWN, 1.0)
			_chao(0.0)
			_fitas(1.0, 0.0)
	elif _ct < T_MURCHA + T_CHAO + T_SOME:
		_fase = 2
		var s := (_ct - T_MURCHA - T_CHAO) / T_SOME
		var dy := 0.75 * s * s
		global_position = _p1 - _gn * dy
		_chao(dy)
		_fitas(1.0, dy)
		mat_l.set_shader_parameter(U_LINEW, 1.0 - smoothstep(0.55, 1.0, s))   # as fitas afinam no fim (a caixa fica)
	else:
		state = 0
		set_process(false)
		queue_free()

## plano do chão no espaço do paraquedas (o shader deita o pano e as linhas nele); afunda = quanto o chão "desce" no fim
func _chao(afunda: float) -> void:
	var gt := global_transform
	var gl := gt.basis.transposed() * _gn
	var pl := Vector4(gl.x, gl.y, gl.z, _gn.dot(_gp - gt.origin) - afunda)
	mat_v.set_shader_parameter(U_GROUND, pl)
	mat_l.set_shader_parameter(U_GROUND, pl)

## pouso: o ponto de encontro vai primeiro para o lado (alto, por cima da caixa) e depois desce até o chão além do lado
## curto; cada fita sai da manilha reta até ele e só dobra encostada na beirada (nunca solta no ar); com ele no chão
## assenta rente à parede e pelo chão (_fita). afunda: o fim, afundando
func _fitas(x: float, afunda: float) -> void:
	var c0 := _top.affine_inverse() * _cw0
	var eh := smoothstep(0.0, 0.45, x)
	var ev := smoothstep(0.3, 0.75, x)
	var c := Vector3(lerpf(c0.x, _cf.x, eh), lerpf(c0.y, _cf.y, ev) - afunda, lerpf(c0.z, _cf.z, eh))
	# com o encontro no chão, a fita cai encostando na parede e no chão (todos os pontos juntos: a dobra mais suave);
	# as do lado oposto, já deitadas na tampa, escorregam antes para a moldura do lado comprido (rf)
	var u := smoothstep(0.75, 1.0, x)
	var rf := smoothstep(0.55, 0.85, x)
	var m := global_transform.affine_inverse() * _top
	var cols := [[], [], [], [], [], [], []]
	var ps: Array[Vector3] = []
	for j in 4:
		var sj: Vector3 = MANILHAS[j]
		var r := _fita(sj, c, u, rf, afunda)
		for k in 7:
			var q: Vector4 = r[k]
			var ql := m * Vector3(q.x, q.y, q.z)
			cols[k].append(Vector4(ql.x, ql.y, ql.z, q.w))
		ps.append(m * sj)
	for k in 7:
		var cc: Array = cols[k]
		mat_l.set_shader_parameter(U_P[k], Projection(cc[0], cc[1], cc[2], cc[3]))
	mat_l.set_shader_parameter(U_RIS, _proj(ps))
	var cl := m * c
	var noc := 1.0 - clampf((c.y + afunda - _cf.y) / 0.08, 0.0, 1.0)
	mat_l.set_shader_parameter(U_CONF, Vector4(cl.x, cl.y, cl.z, 1.0 + noc))
	var wn := m.basis * Vector3(signf(_cf.x), 0.0, 0.0)
	mat_l.set_shader_parameter(U_WALL, Vector4(wn.x, wn.y, wn.z, 0.0))

## uma fita no pouso (espaço de top), pontos 1..7 do encontro c para a manilha s (w = 2 × superfície + quanto já
## deitou; superfície 0 chão, 1 parede do lado curto, 2 beirada, 3 topo). Reta enquanto o encontro está acima da tampa;
## quando ele desce, dobra só na beirada por onde sai da caixa, encostada nela, e cai um pouco pela gravidade até ele;
## com o encontro no chão (u) desce rente à parede do lado curto (1,5 cm) inclinada para ele, faz a curva no pé e vai
## pelo chão com uma folga leve. A do lado curto oposto cai na diagonal da tampa e escorrega (rf) para a moldura do lado
## comprido (na altura da tampa, por fora da borda dela: nunca cruza a abertura, aberta ou fechada), passa por cima da
## argola da outra manilha (em pé, 5 cm acima da beirada) e desce pela quina, por fora da outra fita (2,2 cm da parede)
func _fita(s: Vector3, c: Vector3, u: float, rf: float, afunda: float) -> Array:
	var tampa := TAMPA_Y + 0.015
	var chao := -ALT_ENGATE + 0.015 - afunda
	var tx := _sai_caixa(s, c)
	if tx < 0.0:
		var rr := []
		for k in range(1, 8):
			rr.append(_v4(c.lerp(s, float(k) / 8.0), 0.0))
		return rr
	var sx := signf(c.x)
	var sz := signf(s.z)
	var e := s.lerp(c, tx)
	var lf := clampf((tampa - e.y) / 0.04, 0.0, 1.0)        # quanto já dobra na beirada (deitada na tampa)
	e.y = maxf(e.y, tampa)
	if signf(s.x) == sx:
		# do lado do encontro: só a beirada curta (a manilha já fica nela)
		var l := s.lerp(e, 0.15)
		l.y = lerpf(l.y, tampa, lf)
		var h := _pende(e, c, lf, chao, [1.0 / 6.0, 2.0 / 6.0, 0.5, 4.0 / 6.0, 5.0 / 6.0])
		var zw := lerpf(e.z, c.z, 0.35)
		var wb := Vector3(sx * (BEIRA.x + 0.005), chao + 0.07, zw)
		var q2 := Vector3(sx * (BEIRA.x + 0.09), chao, lerpf(zw, c.z, 0.2))
		var q1 := _folga(q2, c, s)
		var wt := e.lerp(wb, 0.25)
		wt.x = wb.x
		return [_v4(h[4].lerp(q1, u), u), _v4(h[3].lerp(q2, u), u), _v4(h[2].lerp(wb.lerp(q2, 0.5), u), 4.0 + u),
			_v4(h[1].lerp(wb, u), 2.0 + u), _v4(h[0].lerp(wt, u), 2.0 + u), _v4(e, 4.0 + lf), _v4(l, 6.0 + lf)]
	# do lado oposto: da diagonal (d) para a moldura do lado comprido
	var d7 := s.lerp(e, 0.1)
	var d6 := s.lerp(e, 0.9)
	var d5 := s.lerp(e, 0.95)
	d7.y = lerpf(d7.y, tampa, lf)
	d6.y = lerpf(d6.y, tampa, lf)
	d5.y = lerpf(d5.y, tampa, lf)
	var p7 := d7.lerp(Vector3(s.x - signf(s.x) * 0.04, tampa, sz * 0.47), rf)
	var p6 := d6.lerp(Vector3(sx * 0.545, tampa, sz * 0.472), rf)
	var p5 := d5.lerp(Vector3(sx * 0.6, tampa, sz * 0.475), rf)
	var p4 := e.lerp(Vector3(sx * BEIRA.x, tampa, sz * 0.478), rf)
	# por cima da argola da outra manilha (em pé em x = ±0,6, de z ±0,415 a ±0,485, até 1,3 cm acima do engate)
	p5.y += 0.058 * lf * (1.0 - smoothstep(0.045, 0.055, absf(p5.z - sz * 0.45)))    # só com a beira da fita nela
	var h := _pende(p4, c, lf, chao, [0.25, 0.5, 0.75])
	var zw := lerpf(p4.z, c.z, 0.15)
	var wb := Vector3(sx * (BEIRA.x + 0.012), chao + 0.07, zw)
	var q2 := Vector3(sx * (BEIRA.x + 0.11), chao, lerpf(zw, c.z, 0.2))
	var q1 := _folga(q2, c, s)
	return [_v4(h[2].lerp(q1, u), u), _v4(h[1].lerp(q2, u), u), _v4(h[0].lerp(wb, u), 2.0 + u), _v4(p4, 4.0 + lf),
		_v4(p5, 6.0 + lf), _v4(p6, 6.0 + lf), _v4(p7, 6.0 + lf)]

## pendurada da beirada e até o encontro c, nas frações fs, com a barriga da gravidade (só depois de dobrar)
static func _pende(e: Vector3, c: Vector3, lf: float, chao: float, fs: Array) -> Array[Vector3]:
	var dl := e.distance_to(c)
	var h: Array[Vector3] = []
	for f: float in fs:
		var q := e.lerp(c, f)
		q.y = maxf(q.y - 0.05 * dl * sin(PI * f) * lf, chao)
		h.append(q)
	return h

## no chão, do pé q2 até o encontro c: o meio com uma folga de lado (cada fita para um lado)
func _folga(q2: Vector3, c: Vector3, s: Vector3) -> Vector3:
	var dq := c - q2
	return q2.lerp(c, 0.5) + Vector3(-dq.z, 0.0, dq.x).normalized() * (0.07 * sin(s.x * 3.0 + s.z * 5.0 + _seed))

static func _v4(v: Vector3, w: float) -> Vector4:
	return Vector4(v.x, v.y, v.z, w)

## fração do caminho de s (na tampa) até c em que ele sai da caixa vista de cima (pela beirada); -1 se não sai
static func _sai_caixa(s: Vector3, c: Vector3) -> float:
	var t := 2.0
	var dx := c.x - s.x
	var dz := c.z - s.z
	if absf(dx) > 1e-6:
		t = minf(t, (signf(dx) * BEIRA.x - s.x) / dx)
	if absf(dz) > 1e-6:
		t = minf(t, (signf(dz) * BEIRA.y - s.z) / dz)
	return t if t <= 1.0 else -1.0

static func _proj(p: Array[Vector3]) -> Projection:
	return Projection(Vector4(p[0].x, p[0].y, p[0].z, 1.0), Vector4(p[1].x, p[1].y, p[1].z, 1.0),
		Vector4(p[2].x, p[2].y, p[2].z, 1.0), Vector4(p[3].x, p[3].y, p[3].z, 1.0))

## as 4 manilhas da caixa no espaço do paraquedas (as fitas terminam nelas; o pacote se põe por elas)
func _manilhas() -> void:
	var m := global_transform.affine_inverse() * _top
	var ps: Array[Vector3] = []
	for j in 4:
		ps.append(m * (MANILHAS[j] as Vector3))
	mat_l.set_shader_parameter(U_RIS, _proj(ps))

## abertura: -1..0 a vela saindo do pacote, 0 a vela de comprido; depois enche cada vez mais rápido até passar do
## tamanho de uma vez (o tranco) e volta balançando até 1
static func _abre(t: float) -> float:
	if t < T_SAI:
		return -1.0 + t / T_SAI
	if t < T_VELA:
		return 0.0
	if t < T_PICO:
		return TRANCO * (t - T_VELA) / (T_PICO - T_VELA)
	var y := t - T_PICO
	return 1.0 + (TRANCO - 1.0) * exp(-y * 7.0) * cos(y * 9.0)

## superfície da cúpula: gomo com o estufado (f = 0..1 de uma costura à outra) e, na bainha (sc = 1), o arco
static func _sup(th: float, f: float, ph: float, he: float, ye: float, sc: float) -> Vector3:
	var lb := sin(PI * f)
	var r := R_MAX * cos(ph) * (1.0 + LOBE * lb)
	var y := ye + he * sin(ph) + SCALLOP * lb * sc
	return Vector3(cos(th) * r, y, sin(th) * r)

## monta as duas malhas (uma vez para todos os paraquedas)
static func _monta() -> void:
	if _mv != null:
		return
	# perfil da cúpula: elipse (raio R_MAX, semieixo vertical he) de PHI0 (bainha) até o respiro
	var he := DOME_H / (1.0 - sin(PHI0))
	var ye := HEM_Y - he * sin(PHI0)
	var phv := acos(VENT_R / R_MAX)
	# fileiras igualmente espaçadas ao longo do gomo (v = fração do comprimento: a abertura e o murchar usam)
	var ns := 256
	var acc := PackedFloat32Array()
	acc.resize(ns + 1)
	acc[0] = 0.0
	var prev := Vector2(R_MAX * cos(PHI0), ye + he * sin(PHI0))
	for i in range(1, ns + 1):
		var ph := lerpf(PHI0, phv, float(i) / float(ns))
		var cur := Vector2(R_MAX * cos(ph), ye + he * sin(ph))
		acc[i] = acc[i - 1] + cur.distance_to(prev)
		prev = cur
	_arc = acc[ns]
	var phis := PackedFloat32Array()
	var k := 0
	for j in NR + 1:
		var a := _arc * float(j) / float(NR)
		while k < ns - 1 and acc[k + 1] < a:
			k += 1
		var fr := clampf((a - acc[k]) / maxf(acc[k + 1] - acc[k], 1e-6), 0.0, 1.0)
		phis.append(lerpf(PHI0, phv, (float(k) + fr) / float(ns)))
	var vy := ye + he * sin(phv)
	# ---- velame: cada gomo com os seus vértices (a costura fica com vinco: um gomo estufa de cada lado)
	var vs := PackedVector3Array()
	var nm := PackedVector3Array()
	var uv := PackedVector2Array()
	var cl := PackedColorArray()
	var ix := PackedInt32Array()
	var nrow := NR + 2          # fileiras de vértices: bainha .. respiro + o aro
	var e := 0.002
	var rim_n := Vector2(0.04, 0.07).normalized()
	for g in NG:
		for c in NC + 1:
			var f := float(c) / float(NC)
			var u := (float(g) + f) / float(NG)
			var th := u * TAU
			var df := e * float(NG) / TAU
			for j in NR + 1:
				var ph := phis[j]
				var p := _sup(th, f, ph, he, ye, 1.0 if j == 0 else 0.0)
				var dt := _sup(th + e, f + df, ph, he, ye, 0.0) - _sup(th - e, f - df, ph, he, ye, 0.0)
				var dp := _sup(th, f, ph + e, he, ye, 0.0) - _sup(th, f, ph - e, he, ye, 0.0)
				var n := dt.cross(dp).normalized()
				if n.dot(p - Vector3(0.0, ye, 0.0)) < 0.0:
					n = -n
				vs.append(p)
				nm.append(n)
				uv.append(Vector2(u, float(j) / float(NR)))
				cl.append(Color(sin(PI * f), 0.0, 0.0, 1.0))
			# o aro do respiro: uma beirada curta virada para dentro e para cima
			var rr := VENT_R - 0.07
			vs.append(Vector3(cos(th) * rr, vy + 0.04, sin(th) * rr))
			nm.append(Vector3(cos(th) * rim_n.x, rim_n.y, sin(th) * rim_n.x))
			uv.append(Vector2(u, 1.08))
			cl.append(Color(0.0, 0.0, 0.0, 1.0))
	# lado de fora = face da frente (o Godot desenha a frente no sentido horário)
	var b0 := 0
	var flip := (vs[b0 + nrow] - vs[b0]).cross(vs[b0 + 1] - vs[b0]).dot(nm[b0]) > 0.0
	for g in NG:
		var base := g * (NC + 1) * nrow
		for c in NC:
			for j in nrow - 1:
				var i0 := base + c * nrow + j
				var i1 := i0 + nrow
				var i2 := i1 + 1
				var i3 := i0 + 1
				if flip:
					ix.append_array(PackedInt32Array([i0, i3, i1, i1, i3, i2]))
				else:
					ix.append_array(PackedInt32Array([i0, i1, i3, i1, i2, i3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = cl
	arr[Mesh.ARRAY_INDEX] = ix
	var mv := ArrayMesh.new()
	mv.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# o shader leva o pano para fora do lugar de repouso (vela, tranco, deitado no chão): caixa que cobre tudo
	var env := AABB(Vector3(-4.8, -2.8, -4.8), Vector3(9.6, 14.6, 9.6))
	mv.custom_aabb = env
	# ---- linhas: fitinhas (o shader vira para a câmera). UV = (0 no encontro .. 1 na ponta, lado), UV2 = (volta da
	# costura, 1 = pacote), COLOR = qual manilha (um 1; tudo 0 = linha de suspensão)
	var lv := PackedVector3Array()
	var ln := PackedVector3Array()
	var lu := PackedVector2Array()
	var lu2 := PackedVector2Array()
	var lc := PackedColorArray()
	var li := PackedInt32Array()
	var hr := R_MAX * cos(PHI0)
	for i in NG:
		var u := float(i) / float(NG)
		var th := u * TAU
		var hem := Vector3(cos(th) * hr, HEM_Y, sin(th) * hr)
		var b := lv.size()
		for s in SEG_LINHA + 1:
			var sf := float(s) / float(SEG_LINHA)
			for sd in [-1.0, 1.0]:
				lv.append(hem * sf)
				ln.append(Vector3.UP)
				lu.append(Vector2(sf, sd))
				lu2.append(Vector2(u, 0.0))
				lc.append(Color(0.0, 0.0, 0.0, 0.0))
		for s in SEG_LINHA:
			var a := b + s * 2
			li.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))
	# fitas: 9 pontos, do encontro (0) à manilha (1); no pouso elas dobram nos do meio
	for j in 4:
		var m: Vector3 = (MANILHAS[j] as Vector3) + Vector3(0.0, -RISER_H, 0.0)
		var oh := Color(1.0 if j == 0 else 0.0, 1.0 if j == 1 else 0.0, 1.0 if j == 2 else 0.0, 1.0 if j == 3 else 0.0)
		var b := lv.size()
		for s in 9:
			var sf := float(s) / 8.0
			for sd in [-1.0, 1.0]:
				lv.append(m * sf)
				ln.append(Vector3.UP)
				lu.append(Vector2(sf, sd))
				lu2.append(Vector2(0.0, 0.0))
				lc.append(oh)
		for s in 8:
			var a := b + s * 2
			li.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))
	_pacote(lv, ln, lu, lu2, lc, li)
	var la := []
	la.resize(Mesh.ARRAY_MAX)
	la[Mesh.ARRAY_VERTEX] = lv
	la[Mesh.ARRAY_NORMAL] = ln
	la[Mesh.ARRAY_TEX_UV] = lu
	la[Mesh.ARRAY_TEX_UV2] = lu2
	la[Mesh.ARRAY_COLOR] = lc
	la[Mesh.ARRAY_INDEX] = li
	var ml := ArrayMesh.new()
	ml.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, la)
	ml.custom_aabb = env
	_ml = ml
	_mv = mv

## o pacote guardado, no espaço de top (a tampa em TAMPA_Y): caixa de lona fofa, sem o fundo (UV2.y = 1). O shader põe
## na moldura das manilhas e só desenha guardado (12 triângulos, na mesma malha das linhas)
static func _pacote(lv: PackedVector3Array, ln: PackedVector3Array, lu: PackedVector2Array, lu2: PackedVector2Array,
		lc: PackedColorArray, li: PackedInt32Array) -> void:
	var hx := PACOTE.x * 0.5
	var hz := PACOTE.z * 0.5
	var y0 := Vector3(0.0, TAMPA_Y, 0.0)
	var y1 := Vector3(0.0, TAMPA_Y + PACOTE.y, 0.0)
	var ins := 0.015            # a beirada de cima entra um pouco (lona fofa)
	var vs: Array[Vector3] = []
	var ns: Array[Vector3] = []
	var tris: Array = []        # [a, b, c, normal da face]
	for fn: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var tg := Vector3(-fn.z, 0.0, fn.x)
		var hw := hz if fn.x != 0.0 else hx
		var hd := hx if fn.x != 0.0 else hz
		var b := vs.size()
		vs.append(fn * hd - tg * hw + y0)
		vs.append(fn * hd + tg * hw + y0)
		vs.append(fn * (hd - ins) + tg * (hw - ins) + y1)
		vs.append(fn * (hd - ins) - tg * (hw - ins) + y1)
		var nt := (fn + Vector3(0.0, 0.7, 0.0)).normalized()
		ns.append(fn)
		ns.append(fn)
		ns.append(nt)
		ns.append(nt)
		tris.append([b, b + 1, b + 2, fn])
		tris.append([b, b + 2, b + 3, fn])
	var c0 := vs.size()
	vs.append(y1 + Vector3(0.0, 0.025, 0.0))
	ns.append(Vector3.UP)
	for q: Vector3 in [Vector3(hx - ins, 0.0, hz - ins), Vector3(-(hx - ins), 0.0, hz - ins),
			Vector3(-(hx - ins), 0.0, -(hz - ins)), Vector3(hx - ins, 0.0, -(hz - ins))]:
		vs.append(q + y1)
		ns.append(Vector3(signf(q.x) * 0.35, 1.0, signf(q.z) * 0.35).normalized())
	for i in 4:
		tris.append([c0, c0 + 1 + i, c0 + 1 + (i + 1) % 4, Vector3.UP])
	var base := lv.size()
	for i in vs.size():
		lv.append(vs[i])
		ln.append(ns[i])
		lu.append(Vector2.ZERO)
		lu2.append(Vector2(0.0, 1.0))
		lc.append(Color(0.0, 0.0, 0.0, 0.0))
	# frente no sentido horário (vista de fora)
	for t: Array in tris:
		var a: int = t[0]
		var b: int = t[1]
		var c: int = t[2]
		var fnn: Vector3 = t[3]
		if (vs[b] - vs[a]).cross(vs[c] - vs[a]).dot(fnn) > 0.0:
			li.append_array(PackedInt32Array([base + a, base + c, base + b]))
		else:
			li.append_array(PackedInt32Array([base + a, base + b, base + c]))
