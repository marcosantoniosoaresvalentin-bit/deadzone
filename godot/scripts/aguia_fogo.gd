## ÁGUIA DE FOGO: o visual da skin lendária da águia (pets.gd "aguia_fogo"). eagle.gd (skin "fogo") cria este nó como
## filho da águia e chama montar(águia); para trocar de volta chama desmontar() e apaga o nó. É a mesma águia (o mesmo
## esqueleto, as mesmas animações, o mesmo voo e os mesmos gestos), transformada:
##  - a pele (assets/pet/aguia_fogo.gdshader): penas cor de carvão neutro com a brasa só nos veios entre as penas e nas
##    bordas (o desenho das penas da textura de sempre continua), vermelho vivo e laranja-dourado nas pontas das asas e
##    do rabo, veios de brasa correndo do corpo para as pontas (pousada também), pontas douradas no peito, contorno
##    dourado fino na cabeça, no pescoço e na borda das asas, cabeça e pescoço em ouro com penas em escama, bico dourado
##    (base mais escura, faixa de brilho, ponta do gancho escura), olho de íris âmbar com pupila escura e borda laranja;
##    voando, o lado de baixo das asas e a barriga acendem. A luz do lugar tinge pouco (o pôr do sol do saguão não a
##    deixa vermelho-marrom);
##  - chamas presas na pele: a juba (começa atrás dos olhos, colada na nuca, escorrendo pelo pescoço; vista de frente
##    some atrás da cabeça), a franja da borda de trás e da ponta das asas, 4 línguas finas no rabo (para trás ou um
##    pouco para baixo, mais curtas pousada) e (só voando) as costas. Uma malha só
##    (1 desenho) com a mesma pele/esqueleto da águia e a forma "dobrada" (assets/pet/aguia_fogo_chamas.json, de
##    tools/make_aguia_fogo.py): cada chama nasce num ponto da pena e o shader (aguia_chama.gdshader) a abre virada
##    para a câmera, em volta da direção dela (nunca parece tábua). Pousada: chamas calmas, as das asas dobradas
##    pequenas. Voando: maiores e escorrendo para trás com o vento do voo; nenhuma fica pendurada para baixo;
##  - voando (partida, decolagem, reconhecimento, Voo Real, Mortal no Ar): uma fita de fogo contínua atrás das pontas
##    das asas e do rabo, forte indo rápido para a frente e quase apagada pairando (1 desenho; o caminho vai num
##    uniforme como um anel de pontos, a malha é fixa e a placa de vídeo acha a ordem e a idade) e umas brasas soltas; na
##    batida forte da asa um pulso de brilho e (Alta para cima) uma lufada de faíscas das pontas; brasas subindo do
##    corpo (poucas pousada), laranja esfriando para o vermelho, esticadas no sentido em que andam;
##  - Alta para cima: uma luz laranja curta tremendo, sem sombra e sem reflexo (não faz mancha no chão brilhante).
## Leve: tudo o que mexe nas chamas e na pele anima na placa de vídeo; por quadro aqui só se leem uns poucos valores da
## águia e se mandam uns poucos uniformes (só quando mudam) e os pontos da fita. Baixa: 33 chamas (mais largas, para
## a franja continuar emendada), até ~14 partículas vivas, sem luz; Alta: 62 chamas, a luz.
## Escalas: saguão (aguia_pousada ESC 0,8 no nó), vitrine (0,8) e partida (1), com o modelo 2x (eagle.gd S). As chamas
## crescem com o modelo sozinhas; as partículas (no mundo) são reajustadas quando a escala da águia muda.
## Qualidade gráfica: lida ao montar; trocar nas Configurações refaz na hora (grupo graficos.gd GRUPO).
## Integração: aquecer_mats() (materiais para a tela de carregamento) e preparar() (lê os dados e monta as malhas antes).
extends Node3D

const GRAF := preload("res://scripts/graficos.gd")
const PERF := preload("res://scripts/perf.gd")
const SH_CORPO := preload("res://assets/pet/aguia_fogo.gdshader")
const SH_CHAMA := preload("res://assets/pet/aguia_chama.gdshader")
const SH_BRASA := preload("res://assets/pet/aguia_brasa.gdshader")
const MASCARA := "res://assets/pet/aguia_fogo_mascara.png"
const RUIDO := "res://assets/pet/aguia_fogo_ruido.png"
const DADOS := "res://assets/pet/aguia_fogo_chamas.json"
const TEX := ["res://assets/pet/aguia_aguia_0.jpg", "res://assets/pet/aguia_aguia_1.jpg", "res://assets/pet/aguia_aguia_2.jpg"]
## partículas por nível (Baixa, Média, Alta, Ultra, Extrema): brasas do corpo, brasas soltas do rastro, faíscas da
## batida (as faíscas só saem numa janela curta a cada batida forte: vivas ficam ~1/5 do número)
const N_BRASAS := [6, 8, 12, 14, 16]
const N_RASTRO := [8, 10, 14, 16, 18]
const N_FAISCAS := [0, 0, 40, 48, 56]
## fita do rastro: pontos por fita (3 fitas: as pontas das asas e o rabo; cabem 30 no shader)
const N_FITA := [9, 10, 10, 10, 10]
const VIDA_FITA := 0.34            # s que o caminho fica no ar
const LARG_FITA := 0.048           # largura da fita junto da asa (unidades do modelo)
const LUZ_DE := GRAF.ALTA          # luz laranja tremendo a partir deste nível
const VIDA_BRASA := 1.5
const VIDA_RASTRO := 0.7
const VIDA_FAISCA := 0.45
const JANELA_FAISCA := 0.08        # s de faíscas a cada batida forte
# estados da águia (eagle.gd St)
const ST_FLY := 1
const ST_LAND := 2
const ST_TAKEOFF := 4
const ST_RECON := 5

static var _dados := {}
static var _malhas := {}           # "leve" / "toda": malha das chamas (repartida por todas as águias de fogo)
static var _base := {}             # materiais base (o corpo e as chamas são duplicados por águia; as partículas não)
static var _quads := {}
static var _fitas := {}

var _ag = null                     # a águia (eagle.gd); sem tipo para ler o estado dela (st, amp, phase, fold_...)
var _q := -1
var _corpo: ShaderMaterial
var _mat_ch: ShaderMaterial
var _chamas: MeshInstance3D
var _brasas: CPUParticles3D
var _rastro: CPUParticles3D
var _faiscas: CPUParticles3D
var _luz: OmniLight3D
var _fita: MeshInstance3D
var _mat_fita: ShaderMaterial
# pontos do rastro (pontas das asas, borda de trás, rabo): osso, ponto no espaço do osso, ponta da asa?, fita (-1 não)
var _e_osso := PackedInt32Array()
var _e_p := PackedVector3Array()
var _e_ponta := PackedByteArray()
var _e_fita := PackedInt32Array()
var _e_loc := PackedVector3Array() # onde estão agora (no espaço deste nó), para as brasas soltas
var _e_pontas := PackedVector3Array()
# fitas: em _pts, cada fita tem _nf pontos: o 1º é a ponta agora; os outros são um anel com o caminho (w = o tempo em
# que o ponto foi guardado); o shader acha a ordem pelo começo do anel (uniforme cabeca) e a idade pelo tempo (agora)
var _nf := 0
var _pts := PackedVector4Array()
var _cab := Vector4.ZERO           # começo do anel de cada fita
var _ult := 0.0                    # quando a fita guardou o último ponto
var _fita_on := false
var _forca_fita := 0.0
var _esc := -1.0                   # tamanho do modelo no mundo com que as partículas estão ajustadas
var _p_ant := Vector3.INF
var _vel := Vector3.ZERO
var _calor := 0.0
var _pulso := 0.0
var _fase_ant := 0.0
var _jan := 0.0
var _t := 0.0
var _vis := true
var _db := -1.0
var _u_corpo := {}                 # último valor mandado de cada uniforme (do corpo e das chamas)
var _u_ch := {}
var _u_fita := {}
var _quadro := 0
var _saguao := false               # saguão/vestiário/palco (aguia_pousada.gd ou vitrine): ela chama mais atenção parada
var _pousada_sc := false           # a águia é a do saguão (aguia_pousada.gd)
var _chao: MeshInstance3D          # (saguão) brilho laranja suave no chão, debaixo dela
var _mat_chao: StandardMaterial3D
var _st_ant := -1
var _t_dec := 0.0                  # tempo desde o começo da decolagem
var _fita_ok := false              # a fita pode guardar caminho agora (nem decolando, nem perto do chão)
var _chao_p := Vector3.INF         # onde o brilho do chão foi posto por último (só move se ela mexer)

# ------------------------------------------------------------------------------------------------ montar / desmontar
## chamada por eagle.gd logo depois de pôr este nó na águia (antes ou depois de ela estar na cena)
func montar(ag: Node3D) -> void:
	_ag = ag
	name = "AguiaFogo"
	if not is_in_group(GRAF.GRUPO):
		add_to_group(GRAF.GRUPO)
	_q = GRAF.q()
	_montar()

## tira o que foi posto fora deste nó (a malha das chamas no esqueleto) e devolve a pele de sempre; eagle.gd apaga o nó
func desmontar() -> void:
	_limpar()
	_ag = null

## trocou a qualidade nas Configurações: refaz com o novo nível
func graficos_mudou() -> void:
	var q := GRAF.q()
	if q == _q or _ag == null or not is_instance_valid(_ag):
		return
	_q = q
	_limpar()
	_montar()

func _montar() -> void:
	var mi: MeshInstance3D = _ag.mesh
	if mi == null:
		return
	_corpo = (_mat("corpo") as ShaderMaterial).duplicate()
	mi.material_override = _corpo
	var sc = _ag.get_script()
	_pousada_sc = sc != null and String(sc.resource_path).ends_with("aguia_pousada.gd")
	_saguao = _pousada_sc or bool(_ag.get("_vit"))
	_corpo.set_shader_parameter(&"saguao", 1.0 if _saguao else 0.0)
	var sk: Skeleton3D = _ag.sk
	_e_osso = PackedInt32Array()
	_e_p = PackedVector3Array()
	_e_ponta = PackedByteArray()
	_e_fita = PackedInt32Array()
	if sk != null and mi.skin != null:
		_chamas = MeshInstance3D.new()
		_chamas.name = "ChamasAguiaFogo"
		_chamas.mesh = malha(_q <= GRAF.BAIXA)
		_chamas.skin = mi.skin
		_chamas.skeleton = NodePath("..")
		_mat_ch = (_mat("chama") as ShaderMaterial).duplicate()
		_mat_ch.set_shader_parameter(&"saguao", 1.0 if _saguao else 0.0)
		_chamas.material_override = _mat_ch
		_chamas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_chamas.extra_cull_margin = 0.3   # (unidades do modelo) as chamas saem da caixa dos pontos onde nascem
		sk.add_child(_chamas)
		var nfita := 0
		for e in _carregar().get("emissores", []):
			var bi := sk.find_bone(String(e.osso))
			var p: Array = e.p
			var tp := String(e.tipo)
			if bi >= 0:
				var fi := -1
				if (tp == "ponta" or tp == "cauda") and nfita < 3:
					fi = nfita
					nfita += 1
				_e_osso.append(bi)
				_e_p.append(Vector3(p[0], p[1], p[2]))
				_e_ponta.append(1 if tp == "ponta" else 0)
				_e_fita.append(fi)
		_e_loc.resize(_e_osso.size())
		if nfita > 0:
			_nf = int(GRAF.de(N_FITA, _q))
			_fita = MeshInstance3D.new()
			_fita.name = "FitaFogo"
			_fita.top_level = true
			_fita.mesh = malha_fita(nfita, _nf)
			_mat_fita = (_mat("fita") as ShaderMaterial).duplicate()
			_fita.material_override = _mat_fita
			_fita.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_fita.visible = false
			add_child(_fita)
			_pts = PackedVector4Array()
			_pts.resize(30)
			_apaga_fita()
	_brasas = _particulas(int(GRAF.de(N_BRASAS, _q)), VIDA_BRASA, "brasa")
	_brasas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_brasas.direction = Vector3.UP
	_brasas.spread = 35.0
	_brasas.lifetime_randomness = 0.35
	_brasas.color_ramp = _degrade("brasa")
	if not _e_osso.is_empty():
		_rastro = _particulas(int(GRAF.de(N_RASTRO, _q)), VIDA_RASTRO, "brasa")
		_rastro.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
		_rastro.direction = Vector3.UP
		_rastro.spread = 180.0
		_rastro.lifetime_randomness = 0.4
		_rastro.color_ramp = _degrade("rastro")
		var nf := int(GRAF.de(N_FAISCAS, _q))
		if nf > 0:
			_faiscas = _particulas(nf, VIDA_FAISCA, "brasa")
			_faiscas.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
			_faiscas.direction = Vector3.UP
			_faiscas.spread = 180.0
			_faiscas.lifetime_randomness = 0.4
			_faiscas.color_ramp = _degrade("faisca")
	if _q >= LUZ_DE:
		_luz = OmniLight3D.new()
		_luz.name = "LuzFogo"
		_luz.light_color = Color(1.0, 0.5, 0.18)
		_luz.light_energy = 0.8
		_luz.light_specular = 0.0
		_luz.shadow_enabled = false
		add_child(_luz)
	_chao_por(_saguao)
	_esc = -1.0
	_fita_on = false
	_forca_fita = 0.0
	_u_corpo = {}
	_u_ch = {}
	_u_fita = {}
	_db = -1.0
	_vis = true
	_p_ant = Vector3.INF

func _limpar() -> void:
	if _chamas != null and is_instance_valid(_chamas):
		if _chamas.get_parent() != null:
			_chamas.get_parent().remove_child(_chamas)
		_chamas.queue_free()
	_chamas = null
	for n in [_brasas, _rastro, _faiscas, _luz, _fita, _chao]:
		if n != null and is_instance_valid(n):
			remove_child(n)
			n.queue_free()
	_brasas = null
	_rastro = null
	_faiscas = null
	_luz = null
	_fita = null
	_mat_fita = null
	_chao = null
	_mat_chao = null
	_e_osso = PackedInt32Array()
	if _ag != null and is_instance_valid(_ag):
		var mi: MeshInstance3D = _ag.mesh
		if mi != null and mi.material_override == _corpo:
			mi.material_override = _ag.mat
	_corpo = null
	_mat_ch = null

func _particulas(n: int, vida: float, tipo: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Fogo_" + tipo
	p.amount = maxi(n, 1)
	p.lifetime = vida
	p.local_coords = false
	p.particle_flag_align_y = true     # o shader estica a brasa no sentido em que ela anda
	p.emitting = false
	p.mesh = _quad(tipo)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

# ------------------------------------------------------------------------------------------------ por quadro
func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	if _ag == null or _corpo == null or not is_instance_valid(_ag):
		return
	_t += dt
	_quadro += 1
	var mi: MeshInstance3D = _ag.mesh
	# longe (eagle.gd esconde a pele e este nó), escondida ou fora da cena: nada desenha nem solta partícula
	var vis: bool = visible and mi.visible and _ag.is_visible_in_tree()
	if vis != _vis:
		_vis = vis
		if _chamas:
			_chamas.visible = vis
		if _luz:
			_luz.visible = vis
		if not vis:
			_emitir(_brasas, false)
			_emitir(_rastro, false)
			_emitir(_faiscas, false)
			_apaga_fita()
	if not vis:
		_p_ant = Vector3.INF
		PERF.add("aguia_fogo", t0)
		return
	# saguão/vitrine pode mudar depois de montar (vitrine() é chamada depois de a águia entrar na cena)
	var sg: bool = _pousada_sc or bool(_ag.get(&"_vit"))
	if sg != _saguao:
		_saguao = sg
		_corpo.set_shader_parameter(&"saguao", 1.0 if sg else 0.0)
		if _mat_ch:
			_mat_ch.set_shader_parameter(&"saguao", 1.0 if sg else 0.0)
		_chao_por(sg)
	# tamanho do modelo no mundo (S * escala da águia): partículas e luz acompanham
	var esc: float = (_ag.global_transform.basis.x.length()) * float(_ag.S)
	if absf(esc - _esc) > 0.01 * maxf(_esc, 0.01):
		_escala(esc)
	# velocidade pela posição (vale para a partida, o saguão, os gestos e a vitrine)
	var p: Vector3 = _ag.global_position
	if _p_ant != Vector3.INF and dt > 0.0:
		var v := (p - _p_ant) / dt
		if v.length() > 40.0 * esc:
			v = _vel                         # teletransporte (chegou do alto, renasceu): ignora
		_vel = _vel.lerp(v, minf(1.0, dt * 8.0))
	_p_ant = p
	var st := int(_ag.st)
	var rapida := _vel.length() > 0.9 * esc
	var voa := st == ST_FLY or st == ST_RECON or st == ST_TAKEOFF or (st == ST_LAND and rapida)
	_calor = move_toward(_calor, 1.0 if voa else 0.0, dt * (2.5 if voa else 1.0))
	var asas := 1.0 - clampf(float(_ag.fold_), 0.0, 1.0)
	# batida forte: a asa passa do meio da descida
	var ph := float(_ag.phase)
	if asas > 0.5 and float(_ag.amp) > 0.35 and _fase_ant < 0.3 and ph >= 0.3:
		_pulso = 1.0
		_jan = JANELA_FAISCA
	_fase_ant = ph
	_pulso = move_toward(_pulso, 0.0, dt * 3.5)
	_jan -= dt
	# vento nas chamas: para trás do voo, medido no tamanho dela
	var vn := -_vel / maxf(esc * 2.2, 0.01)
	if vn.length() > 1.6:
		vn = vn.normalized() * 1.6
	_uniforme(_corpo, _u_corpo, &"calor", _calor, 0.01)
	_uniforme(_corpo, _u_corpo, &"pulso", _pulso, 0.02)
	if _mat_ch:
		_uniforme(_mat_ch, _u_ch, &"calor", _calor, 0.01)
		_uniforme(_mat_ch, _u_ch, &"asas", asas, 0.01)
		_uniforme(_mat_ch, _u_ch, &"pulso", _pulso, 0.02)
		_uniforme_v(_mat_ch, _u_ch, &"vento", vn, 0.03)
	# a forma "dobrada" da pele (asas dobradas): as chamas acompanham
	if _chamas:
		var db := maxf(float(_ag._db_w), 0.0)
		if absf(db - _db) > 0.001:
			_db = db
			_chamas.set_blend_shape_value(0, db)
	# partículas
	_emitir(_brasas, true)
	var trilha := _calor > 0.35
	_emitir(_rastro, trilha)
	_emitir(_faiscas, _jan > 0.0)
	# a fita é forte com a águia indo rápido para a frente; pairando, pousando ou subindo no lugar (a ponta da asa
	# sobe e desce no mesmo lugar) quase some
	# nada de rastro nos primeiros 0,4 s da decolagem nem (na partida) abaixo de ~1,5 m do chão: vista de trás na
	# subida a fita desceria do rabo até o chão como uma coluna
	if st == ST_TAKEOFF and _st_ant != ST_TAKEOFF:
		_t_dec = 0.0
	_t_dec += dt
	_st_ant = st
	var perto_chao := false
	var fh = null if _saguao else _ag.get(&"_floor_here")
	var ch := -1e6
	if fh != null and float(fh) > -1e8:
		ch = float(fh)
		perto_chao = p.y - ch < 1.5
	# (decolando não tem fita: só depois, já voando, a pelo menos 0,4 s da saída e acima de ~1,5 m do chão; o caminho
	# de antes nem é guardado, então a fita nunca desce até o chão)
	_fita_ok = trilha and not perto_chao and st != ST_TAKEOFF and _t_dec >= 0.4
	if _mat_fita:
		_uniforme(_mat_fita, _u_fita, &"chao_fita", ch, 0.05)
	var alvo_f := 0.0
	if _fita_ok:
		var k_st := 1.0 if st == ST_FLY or st == ST_RECON else 0.2
		alvo_f = k_st * smoothstep(0.8, 2.6, Vector2(_vel.x, _vel.z).length() / maxf(esc, 0.01))
	_forca_fita = move_toward(_forca_fita, alvo_f, dt * (4.0 if alvo_f > _forca_fita else 2.5))
	if trilha or _fita_on or (_jan > 0.0 and _faiscas):
		_pontos(trilha)
	if _chao:
		# no chão, debaixo dos pés (aguia_pousada.gd _pes_pousada: os pés abaixo do centro); só parada
		var a := (1.0 - _calor) * (0.22 + 0.03 * sin(_t * 2.3) + 0.02 * sin(_t * 5.1))
		_chao.visible = a > 0.01
		if _chao.visible and p.distance_squared_to(_chao_p) > 4e-6:
			_chao_p = p
			var pp = _ag.get(&"_pes_pousada")
			var ey: float = _ag.global_transform.basis.y.length()
			var pe := Vector3(p.x, p.y + (float(pp) if pp != null else 0.0) * ey + 0.01, p.z)
			_chao.global_transform = Transform3D(Basis().scaled(Vector3.ONE * 0.62 * esc), pe)
			if absf(a - _mat_chao.albedo_color.a) > 0.01:
				_mat_chao.albedo_color.a = a
	if _luz:
		var f := 0.84 + 0.09 * sin(_t * 17.0) + 0.07 * sin(_t * 41.3 + 1.7)
		_luz.light_energy = (0.45 + 0.3 * _calor + 0.45 * _pulso) * f
	PERF.add("aguia_fogo", t0)

## de onde sai o rastro: pontas das asas, borda de trás e ponta do rabo, na pose de agora. As brasas soltas e as
## faíscas saem daí (no espaço deste nó); as fitas guardam o caminho das pontas e do rabo (no mundo): por quadro só a
## ponta muda e, a cada passo, um ponto novo entra no anel (a idade e a ordem o shader calcula)
func _pontos(trilha: bool) -> void:
	var sk: Skeleton3D = _ag.sk
	var gm := sk.global_transform
	var m := global_transform.affine_inverse() * gm
	var passo := VIDA_FITA / float(maxi(_nf - 1, 1))
	var guarda := trilha and _fita_ok and _t - _ult >= passo
	# recomeço depois de uma pausa: o anel todo vai para a ponta de agora (já velho), para a fita não puxar uma cunha
	# até o caminho antigo (que pode estar lá embaixo, perto do chão)
	var novo := guarda and _t - _ult > VIDA_FITA
	var L := _nf - 1
	_e_pontas.clear()
	for i in _e_osso.size():
		var qo: Vector3 = sk.get_bone_global_pose(_e_osso[i]) * _e_p[i]
		var q: Vector3 = m * qo
		_e_loc[i] = q
		if _e_ponta[i] == 1:
			_e_pontas.append(q)
		var fi := _e_fita[i]
		if fi < 0 or _fita == null:
			continue
		var w: Vector3 = gm * qo
		var b := fi * _nf
		var p0 := _pts[b]
		if p0.w > 0.0 and Vector3(p0.x, p0.y, p0.z).distance_to(w) > 6.0 * maxf(_esc, 0.5):
			_apaga_fita()                    # teletransporte (renasceu, chegou do alto): começa de novo
			return
		_pts[b] = Vector4(w.x, w.y, w.z, 1.0)
		if novo:
			for j in L:
				_pts[b + 1 + j] = Vector4(w.x, w.y, w.z, _t - 2.0 * VIDA_FITA)
		if guarda:
			var h := (int(_cab[fi]) + L - 1) % L
			_cab[fi] = h
			_pts[b + 1 + h] = Vector4(w.x, w.y, w.z, _t)
	if guarda:
		_ult = _t
	if _rastro:
		_rastro.emission_points = _e_loc
	if _faiscas and not _e_pontas.is_empty():
		_faiscas.emission_points = _e_pontas
	if _fita:
		_fita_on = _t - _ult < VIDA_FITA and _forca_fita > 0.01
		_fita.visible = _fita_on and _vis
		if _fita_on:
			_mat_fita.set_shader_parameter(&"pts", _pts)
			_mat_fita.set_shader_parameter(&"agora", _t)
			_mat_fita.set_shader_parameter(&"cabeca", _cab)
			_uniforme(_mat_fita, _u_fita, &"forca", _forca_fita, 0.03)

## esvazia as fitas (o caminho todo velho: o shader não desenha nada)
func _apaga_fita() -> void:
	_fita_on = false
	_forca_fita = 0.0
	_ult = -100.0
	_cab = Vector4.ZERO
	for i in _pts.size():
		_pts[i] = Vector4(0.0, 0.0, 0.0, -100.0)
	if _fita:
		_fita.visible = false

func _emitir(p: CPUParticles3D, on: bool) -> void:
	if p != null and p.emitting != on:
		p.emitting = on

## manda o uniforme só quando muda mais que lim (e sempre quando chega a zero: apagar de vez)
func _uniforme(m: ShaderMaterial, u: Dictionary, k: StringName, v: float, lim: float) -> void:
	var a = u.get(k)
	if a != null and absf(float(a) - v) < lim and not (v == 0.0 and float(a) != 0.0):
		return
	u[k] = v
	m.set_shader_parameter(k, v)

func _uniforme_v(m: ShaderMaterial, u: Dictionary, k: StringName, v: Vector3, lim: float) -> void:
	var a = u.get(k)
	if a != null and (a as Vector3).distance_to(v) < lim and not (v == Vector3.ZERO and a != Vector3.ZERO):
		return
	u[k] = v
	m.set_shader_parameter(k, v)

## a escala da águia mudou (o saguão e a vitrine mudam depois de montar): as partículas no mundo e a luz acompanham.
## Velocidade e caixa/pontos de saída já crescem com a escala do nó; o tamanho, a gravidade e o freio não
func _escala(esc: float) -> void:
	_esc = esc
	var s := float(_ag.S)
	if _brasas:
		_brasas.emission_box_extents = Vector3(0.06, 0.08, 0.07) * s
		_brasas.position = Vector3(0.0, 0.02, 0.0) * s
		_brasas.initial_velocity_min = 0.08 * s
		_brasas.initial_velocity_max = 0.2 * s
		_brasas.gravity = Vector3(0.0, 0.16 * esc, 0.0)
		_brasas.damping_min = 0.02 * esc
		_brasas.damping_max = 0.06 * esc
		_brasas.scale_amount_min = 0.014 * esc
		_brasas.scale_amount_max = 0.025 * esc
	if _rastro:
		_rastro.initial_velocity_min = 0.03 * s
		_rastro.initial_velocity_max = 0.12 * s
		_rastro.gravity = Vector3(0.0, 0.2 * esc, 0.0)
		_rastro.damping_min = 0.1 * esc
		_rastro.damping_max = 0.2 * esc
		_rastro.scale_amount_min = 0.017 * esc
		_rastro.scale_amount_max = 0.031 * esc
	if _mat_fita:
		_mat_fita.set_shader_parameter(&"largura_fita", LARG_FITA * esc)
	if _faiscas:
		_faiscas.initial_velocity_min = 0.35 * s
		_faiscas.initial_velocity_max = 0.7 * s
		_faiscas.gravity = Vector3(0.0, 0.1 * esc, 0.0)
		_faiscas.damping_min = 0.9 * esc
		_faiscas.damping_max = 1.3 * esc
		_faiscas.scale_amount_min = 0.011 * esc
		_faiscas.scale_amount_max = 0.018 * esc
	if _luz:
		_luz.position = Vector3(0.0, 0.06, 0.0) * s
		_luz.omni_range = 0.62 * esc

# ------------------------------------------------------------------------------------------------ recursos repartidos
static func _carregar() -> Dictionary:
	if _dados.is_empty():
		var f := FileAccess.open(DADOS, FileAccess.READ)
		if f:
			var js = JSON.parse_string(f.get_as_text())
			if js is Dictionary:
				_dados = js
	return _dados

## malha das chamas: um quadrado por chama, os quatro cantos no ponto da pele onde ela nasce, com os ossos/pesos desse
## ponto e o deslocamento dele na forma "dobrada". leve = a metade das chamas (Baixa)
static func malha(leve: bool) -> ArrayMesh:
	var k := "leve" if leve else "toda"
	if _malhas.has(k):
		return _malhas[k]
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var C := PackedColorArray()
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := PackedInt32Array()
	var VD := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4471
	# na Baixa vai a metade das chamas, mais largas e um pouco mais compridas: a franja das asas continua emendada (a
	# juba e o rabo, que já se encostam, alargam menos: a cabeça não fica com um tufo grosso)
	for c in _carregar().get("chamas", []):
		var fase := rng.randf()
		if leve and int(c.lite) == 0:
			continue
		var g := int(c.g)
		var kw := 1.0
		var kh := 1.0
		if leve:
			kw = 1.45 if g == 1 else (1.12 if g == 0 else 1.25)
			kh = 1.1 if g == 1 else (1.0 if g == 0 else 1.05)
		var p := Vector3(c.p[0], c.p[1], c.p[2])
		var d := Vector3(c.d[0], c.d[1], c.d[2])
		var db := Vector3(c.b[0], c.b[1], c.b[2])
		var b0 := V.size()
		for cu in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			V.append(p)
			N.append(d)
			U.append(cu)
			U2.append(Vector2(float(c.w) * kw, float(c.h) * kh))
			C.append(Color(fase, float(c.g) / 4.0, float(c.a), 1.0))
			for i in 4:
				B.append(int(c.j[i]))
				W.append(float(c.k[i]))
			VD.append(p + db)
		I.append_array(PackedInt32Array([b0, b0 + 1, b0 + 2, b0, b0 + 2, b0 + 3]))
	var am := ArrayMesh.new()
	if V.is_empty():
		_malhas[k] = am
		return am
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_BONES] = B
	arr[Mesh.ARRAY_WEIGHTS] = W
	arr[Mesh.ARRAY_INDEX] = I
	var bs := []
	bs.resize(Mesh.ARRAY_MAX)
	bs[Mesh.ARRAY_VERTEX] = VD
	bs[Mesh.ARRAY_NORMAL] = N
	am.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	am.add_blend_shape(&"dobrada")
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [bs])
	_malhas[k] = am
	return am

## malha fixa das fitas do rastro: n fitas de np pontos, 2 vértices por ponto (os lados); o shader põe cada vértice no
## ponto do caminho que chega no uniforme pts (o índice vai no UV)
static func malha_fita(n: int, np: int) -> ArrayMesh:
	var k := "%d_%d" % [n, np]
	if _fitas.has(k):
		return _fitas[k]
	var V := PackedVector3Array()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	for f in n:
		# a do rabo (a última) um pouco mais estreita
		var larg := 0.75 if f == n - 1 and n > 2 else 1.0
		var semente := 0.23 + 0.31 * f
		for i in np:
			for lado in [-1.0, 1.0]:
				V.append(Vector3.ZERO)
				U.append(Vector2(f * np + i, lado))
				U2.append(Vector2(i, np - 1))
				C.append(Color(semente, larg, f / 4.0, 1.0))
			if i > 0:
				var a := (f * np + i - 1) * 2
				I.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# os vértices vão para qualquer lugar do mundo: caixa grande (ela só desenha voando, e é um desenho só)
	am.custom_aabb = AABB(Vector3(-2000, -2000, -2000), Vector3(4000, 4000, 4000))
	_fitas[k] = am
	return am

static func _mat(k: String) -> ShaderMaterial:
	if _base.has(k):
		return _base[k]
	var m := ShaderMaterial.new()
	match k:
		"corpo":
			m.shader = SH_CORPO
			m.set_shader_parameter("tex_albedo", load(TEX[0]))
			m.set_shader_parameter("tex_orm", load(TEX[1]))
			m.set_shader_parameter("tex_normal", load(TEX[2]))
			m.set_shader_parameter("tex_mascara", load(MASCARA))
		"chama":
			m.shader = SH_CHAMA
			m.set_shader_parameter("tex_ruido", load(RUIDO))
		"fita":
			m.shader = SH_CHAMA
			m.set_shader_parameter("tex_ruido", load(RUIDO))
			m.set_shader_parameter("fita", 1.0)
			m.set_shader_parameter("forca", 0.0)
			m.set_shader_parameter("vida_fita", VIDA_FITA)
		"brasa":
			m.shader = SH_BRASA
	_base[k] = m
	return m

## (saguão/vestiário) liga ou desliga o brilho laranja suave no chão, debaixo dela
func _chao_por(on: bool) -> void:
	if on and _chao == null:
		_chao_p = Vector3.INF
		_chao = MeshInstance3D.new()
		_chao.name = "BrilhoChaoFogo"
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE
		_chao.mesh = pm
		_mat_chao = StandardMaterial3D.new()
		_mat_chao.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_chao.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat_chao.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_chao.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mat_chao.disable_receive_shadows = true
		_mat_chao.albedo_texture = _brilho_tex()
		_mat_chao.albedo_color = Color(1.0, 0.42, 0.1, 0.0)
		_mat_chao.render_priority = 1      # depois da sombra redonda (senão ela apaga o brilho)
		_chao.material_override = _mat_chao
		_chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_chao.top_level = true
		add_child(_chao)
	elif not on and _chao != null:
		if is_instance_valid(_chao):
			remove_child(_chao)
			_chao.queue_free()
		_chao = null
		_mat_chao = null

static func _brilho_tex() -> GradientTexture2D:
	if not _quads.has("chao"):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_quads["chao"] = gt
	return _quads["chao"]

static func _quad(tipo: String) -> QuadMesh:
	if not _quads.has(tipo):
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE
		qm.material = _mat(tipo)
		_quads[tipo] = qm
	return _quads[tipo]

static func _degrade(k: String) -> Gradient:
	var g := Gradient.new()
	match k:
		# (cores no espaço linear, como o shader as usa: #FFB347 -> #FF4500 -> transparente; nada de branco)
		"brasa":
			g.set_color(0, Color(1.0, 0.45, 0.065, 0.0))
			g.set_color(1, Color(1.0, 0.06, 0.0, 0.0))
			g.add_point(0.12, Color(1.0, 0.45, 0.065, 1.0))
			g.add_point(0.55, Color(1.0, 0.13, 0.005, 0.85))
		"rastro":
			g.set_color(0, Color(1.0, 0.45, 0.065, 0.0))
			g.set_color(1, Color(1.0, 0.06, 0.0, 0.0))
			g.add_point(0.1, Color(1.0, 0.45, 0.065, 1.0))
			g.add_point(0.5, Color(1.0, 0.13, 0.005, 0.8))
		_:
			g.set_color(0, Color(1.0, 0.5, 0.08, 1.0))
			g.set_color(1, Color(1.0, 0.06, 0.0, 0.0))
			g.add_point(0.35, Color(1.0, 0.2, 0.01, 0.95))
	return g

# ------------------------------------------------------------------------------------------------ integração
## materiais para aquecer na tela de carregamento (o corpo, as chamas e a fita como malha comum; as brasas em multimesh)
static func aquecer_mats() -> Array:
	return [_mat("corpo"), _mat("chama"), _mat("fita"), [_mat("brasa"), true]]

## lê os dados das chamas e monta as duas malhas antes (tela de carregamento): a primeira águia de fogo não engasga
static func preparar() -> void:
	malha(true)
	malha(false)
	for k in ["corpo", "chama", "fita", "brasa"]:
		_mat(k)
