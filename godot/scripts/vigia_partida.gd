## VIGIA DA PARTIDA (anti-trapaça): confere tudo o que chega dos outros jogadores antes de valer neste aparelho.
##  - TRAPAÇA COMPROVADA = BANIMENTO NA HORA: dano acima do máximo da arma, arma que não existe, cadência impossível
##    (pelo relógio de quem atirou), vida acima de 100, teleporte ou velocidade impossível a pé (pelo relógio dele),
##    dano de bot impossível. Só vale com mensagem ASSINADA (assinatura.gd): a assinatura é a prova de que foi ele.
##    Quem viu tira o trapaceiro da partida e avisa a sala com a prova; cada aparelho confere a prova sozinho, e o
##    aparelho do próprio trapaceiro, conferindo a própria assinatura, se bane (banimento.gd: conta e aparelho);
##  - a chave de um jogador só vale como prova depois de 35 s sem chegar outra diferente para ele (quem mandar chave
##    falsa no lugar de outro não consegue incriminar ninguém); antes disso a prova fica guardada esperando;
##  - o que pode ser só internet ruim (posição, alcance, parede, voo, "imortal", granada ou loot longe, relógio
##    adiantado) soma PONTOS, que baixam com o tempo; no limite o jogador sai da partida para mim (denúncia automática);
##  - mensagem com assinatura errada (alguém se passando por outro) é jogada fora, sem culpar ninguém;
##  - dano impossível nunca vale, nem sem assinatura; quem roda os bots só troca dentro das regras.
## Sem dado pessoal: IDs do jogo e números da partida.
extends RefCounted

const DZItems = preload("res://scripts/items.gd")
const ASS = preload("res://scripts/assinatura.gd")

const LIMITE := 10.0            # pontos de indício: no limite vai a denúncia (ele continua na partida: 0.99.228)
const PESO := {"posicao": 2.0, "alcance": 2.0, "cadencia": 2.0, "morto": 1.0, "aviao": 1.0, "parede": 1.0,
	"velocidade": 2.0, "voo": 1.0, "imortal": 3.0, "host": 2.0, "granada": 2.0, "loot": 1.0, "atropelo": 2.0,
	"veiculo": 2.0, "bots": 2.0, "relogio": 6.0, "dano": 5.0, "arma": 5.0, "vida": 5.0, "dano_bot": 5.0,
	"teleporte": 5.0, "salto": 2.0}
const BAIXA := 30000            # ms para baixar 1 ponto (internet ruim de vez em quando não acumula)
const MADURA := 35000           # ms sem outra chave diferente para o jogador: a dele vale como prova
const SOCO_DANO := 14.0         # gun.gd: soco
const SOCO_CUSTO := 0.42        # gun.gd: _punch_cd
const SOCO_ALCANCE := 3.5       # 1,35 m do braço + corpo + quem está andando
const BALA_T := 2.2             # gun.gd: a bala da sniper voa até 2,2 s
const VIDA_MAX := 100.0
const BOT_TETO := 335.0         # bots.gd: maior tiro de bot num jogador (12 na cabeça) com folga
const TELEPORTE_M := 80.0       # andar isso (m) entre duas amostras seguidas (0,5 s) a pé, sem motivo do jogo
const TELEPORTE_ENTRE := 10000  # ms (relógio dele) entre os dois teleportes que comprovam a trapaça
const TELEPORTE_LONGE := 30.0   # o 2º teleporte vai para um lugar novo (não volta para onde estava no 1º)
const ABAIXO_Y := -0.5          # abaixo do nível do mar: nadando, mergulhando ou embaixo do mapa (o jogo puxa de volta)
const QUEDA_M := 20.0           # subiu ou desceu isso entre duas amostras: queda, resgate do jogo (não é passo a pé)
const RAPIDO := 25.0            # m/s a pé por 1,5 s ou mais, sem motivo do jogo = trapaça de velocidade
const RAPIDO_IND := 9.5         # m/s a pé: acima disso conta ponto (correndo são 6,2)

var net                         # match_net (br_net / contra_net)
var me := ""
var tag := ""                   # marca da partida (vai assinada: mensagem de outra partida não vale aqui)
var chaves := {}                # id -> [CryptoKey, ...] (as chaves que chegaram para ele nesta partida)
var conflito := {}              # id -> true: chegaram chaves diferentes (nada dele vale como prova)
var banidos := {}               # id -> motivo (fora da partida para mim)
var pontos := {}                # id -> pontos de indício
var registro: Array = []        # o que aconteceu (testes e denúncia automática)
var on_ban: Callable            # (id, motivo, provas: Array, certeza: bool)
var on_suspeito: Callable       # (id): pontos de indício no limite, só a denúncia (match_net)
var _suspeitos := {}            # id -> true: já denunciado nesta partida
var agora := -1                 # testes: relógio fixo em ms (-1 = relógio do jogo)
var _j := {}                    # id -> ficha (amostras assinadas, armas, tiros, granadas...)
var _ult := {}                  # id -> {tipo: ms do último ponto}
var _pts_t := {}                # id -> ms da última baixa dos pontos
var _pems := {}                 # id -> [texto das chaves]
var _chave_ms := {}             # id -> quando chegou a primeira chave dele
var _pend := {}                 # id -> [motivo, provas]: comprovado, esperando a chave dele valer como prova
var _certos := {}               # id -> true: já saiu o banimento com prova
var _host_ant := ""             # quem rodava os bots antes da última troca (avisos atrasados dele ainda valem)
var _host_ant_ms := 0
var _dz := 0                    # hora de verdade - relógio deste aparelho (mudou = este aparelho parou ou mudou a hora)
var _dz_ok := false
var _dv_teto := 0.0             # >= 0 e >= todo "dv" guardado nas fichas (atalho do _relogio; refeito no tick)

static var _tetos := {}         # tetos de dano guardados na primeira conta (conferir o meu próprio tiro também)

func _init(n = null, eu := "", marca := "") -> void:
	net = n
	me = eu
	tag = marca

func _ms() -> int:
	return agora if agora >= 0 else Time.get_ticks_msec()

## hora de verdade (ms): não para quando este aparelho dorme
func _hora_ms() -> int:
	return agora if agora >= 0 else int(Time.get_unix_time_from_system() * 1000.0)

# ---------------- tabelas das armas ----------------
## maior dano possível de UM acerto (bala ou chumbo, cabeça incluída) da arma, com folga de 15%
static func teto(wid: String) -> float:
	if _tetos.is_empty():
		_tetos["soco"] = SOCO_DANO * 1.15 + 0.5
		for k in DZItems.WEAPONS:
			var W: Dictionary = DZItems.WEAPONS[k]
			var pel := maxi(1, int(W.get("pellets", 1)))
			var base := float(W.dmg) / float(pel) * (1.25 if pel > 1 else 1.0)
			_tetos[k] = base * 2.0 * 1.15 + 0.5
	return float(_tetos.get("soco" if wid == "" else wid, 0.0))

## tempo mínimo entre dois acertos (s): cadência da arma dividida pelos chumbos
static func custo(wid: String) -> float:
	if wid == "" or wid == "soco":
		return SOCO_CUSTO
	var W: Dictionary = DZItems.WEAPONS.get(wid, {})
	if W.is_empty():
		return 0.05
	return float(W.rate) / float(maxi(1, int(W.get("pellets", 1))))

static func chumbos(wid: String) -> int:
	var W: Dictionary = DZItems.WEAPONS.get(wid, {})
	return 1 if W.is_empty() else maxi(1, int(W.get("pellets", 1)))

## distância máxima de um acerto (m)
static func alcance(wid: String) -> float:
	if wid == "" or wid == "soco":
		return SOCO_ALCANCE
	var W: Dictionary = DZItems.WEAPONS.get(wid, {})
	if W.is_empty():
		return 0.0
	var vel := float(W.get("VEL", 0.0))
	return vel * BALA_T if vel > 0.0 else DZItems.alcance_bala(W)     # tiro reto: até 400 m (escopeta: o alcance dela)

## a bala voa (sniper): acertos de tiros diferentes podem chegar mais juntos (s a mais na conta da cadência)
static func voo(wid: String) -> float:
	var W: Dictionary = DZItems.WEAPONS.get(wid, {})
	return BALA_T if float(W.get("VEL", 0.0)) > 0.0 else 0.0

static func arma_valida(wid: String) -> bool:
	return wid == "soco" or DZItems.WEAPONS.has(wid)

## arma de quem atirou ("Nome|arma"; o nome pode ter "|")
static func arma_de(by: String) -> String:
	if by == "":
		return "soco"
	var w := by.get_slice("|", by.get_slice_count("|") - 1)
	return "soco" if w == "" else w

## número que veio pela rede: nulo, texto, lista ou infinito = pad (float() e bool() em nulo fecham o APK de lançamento)
static func numero(x, pad: float) -> float:
	if x is int:
		return float(x)
	if x is float and is_finite(x):
		return x
	return pad

## acertos de um aviso de tiro: [[dano, cabeça], ...] ("l" = vários chumbos no mesmo quadro). Dano que não é número
## vira INF (tiro() recusa: dano impossível); cabeça que não é true/false vira false
static func acertos(d: Dictionary) -> Array:
	var l = d.get("l")
	if l == null:
		return [[numero(d.get("d", 0.0), INF), d.get("h") is bool and d.get("h")]]
	var out := []
	if not (l is Array):
		return [[INF, false]]
	for it in l:
		if not (it is Array) or (it as Array).size() < 2:
			return [[INF, false]]
		out.append([numero(it[0], INF), it[1] is bool and it[1]])
	return out

## o meu próprio tiro passou do teto da arma? (valor da arma mexido na memória deste aparelho)
static func meu_tiro_ok(wid: String, dano: float) -> bool:
	return arma_valida(wid) and dano >= 0.0 and dano <= teto(wid)

# ---------------- fichas ----------------
func _ficha(pid: String) -> Dictionary:
	if not _j.has(pid):
		_j[pid] = {"am": [], "run": [], "w": {}, "tiros": [], "crd": 4.0, "crd_t": _ms(), "nd": {}, "ng": [], "lt": [],
			"vb": [], "dano": [], "qv": {}, "qmax": -1, "voo": -1, "vh_ms": 0, "morto": -1}
	return _j[pid]

func _entrada(pid: String) -> Dictionary:
	if net == null:
		return {}
	var e: Dictionary = (net.peers as Dictionary).get(pid, {})
	if e.is_empty():
		var f = net.get("foes")
		if f is Dictionary:
			e = (f as Dictionary).get(pid, {})
	return e

## onde ele está: a última amostra assinada (até 3 s) ou, sem ela, o último estado. {} = não sei
## {p, mov (veículo/ar/atropelado), idade (s)}
func _onde(pid: String) -> Dictionary:
	var am: Array = _ficha(pid).am
	if not am.is_empty():
		var a: Dictionary = am[-1]
		var idade := float(_ms() - int(a.t)) / 1000.0
		if idade <= 3.0:
			return {"p": a.p, "mov": int(a.vh) >= 0 or int(a.air) != 0 or bool(a.fl) or bool(a.nv), "idade": idade}
	var e := _entrada(pid)
	if e.is_empty() or not e.has("tpos"):
		return {}
	return {"p": e.tpos, "mov": int(e.get("vh", -1)) >= 0 or int(e.get("air", 0)) != 0 or bool(e.get("fl", false)), "idade": 0.0}

## está nesta partida (na lista combinada ou mandando o próprio estado)
func participa(pid: String) -> bool:
	if pid == "" or pid == me or banidos.has(pid) or net == null:
		return false
	var lista = net.get("all_ids")
	if lista is Array and (lista as Array).has(pid):
		return true
	var mem = net.get("members")
	if mem is Array and (mem as Array).has(pid):
		return true
	return not _entrada(pid).is_empty()

func _reg(tipo: String, pid: String, info := "") -> void:
	registro.append({"t": _ms(), "tipo": tipo, "id": pid, "info": info})
	if registro.size() > 300:
		registro.pop_front()

## quantas vezes aconteceu (testes)
func conta(tipo: String, pid := "") -> int:
	var n := 0
	for r in registro:
		if String(r.tipo) == tipo and (pid == "" or String(r.id) == pid):
			n += 1
	return n

# ---------------- chaves e assinaturas ----------------
## chave pública de um jogador (ele manda a cada 30 s). Outra diferente para o mesmo jogador = conflito
func chave(pid: String, pem: String) -> void:
	if pid == "" or pem == "" or pid == me:
		return
	var l: Array = _pems.get(pid, [])
	if l.has(pem) or l.size() >= 3:
		return
	var k := ASS.chave_de(pem)
	if k == null:
		return
	l.append(pem)
	_pems[pid] = l
	var ks: Array = chaves.get(pid, [])
	ks.append(k)
	chaves[pid] = ks
	if ks.size() == 1:
		_chave_ms[pid] = _ms()
	elif not conflito.has(pid):
		conflito[pid] = true
		_pend.erase(pid)
		_reg("conflito", pid, "chaves diferentes")

## a chave dele já vale como prova (uma só, há 35 s)
func _madura(pid: String) -> bool:
	return chaves.has(pid) and not conflito.has(pid) and _ms() - int(_chave_ms.get(pid, _ms())) >= MADURA

## 1 = assinada por ele (desta partida e nova), 0 = sem assinatura (ou ainda sem a chave dele), -1 = não foi ele
func assinatura(pid: String, raw: String, d: Dictionary) -> int:
	if raw == "" or not d.has("_sg"):
		return 0
	var ks: Array = chaves.get(pid, [])
	if ks.is_empty():
		return 0
	var ok := false
	for k in ks:
		if ASS.confere(raw, k) == 1:
			ok = true
			break
	if not ok:
		_reg("falso", pid, String(d.get("k", "estado")))
		return -1
	if String(d.get("_mt", "")) != tag or not _nova(pid, int(d.get("_q", -1))):
		_reg("repetida", pid, String(d.get("k", "estado")))
		return -1
	return 1

## mensagem importante: com a chave dele aqui, tem que vir assinada por ele
func _critico(pid: String, raw: String, d: Dictionary) -> int:
	var r := assinatura(pid, raw, d)
	if r == 0 and chaves.has(pid):
		_reg("falso", pid, "sem assinatura: " + String(d.get("k", "")))
		return -1
	return r

## número da mensagem ainda não visto (a mesma mensagem mandada de novo não vale)
func _nova(pid: String, q: int) -> bool:
	if q < 0:
		return false
	var j := _ficha(pid)
	var vistos: Dictionary = j.qv
	var mx := int(j.qmax)
	if q <= mx - 400 or vistos.has(q):
		return false
	vistos[q] = true
	if q > mx:
		j.qmax = q
		if vistos.size() > 600:
			for x in vistos.keys():
				if int(x) <= q - 400:
					vistos.erase(x)
	return true

# ---------------- pontos e banimento ----------------
func _indicio(pid: String, tipo: String, info := "") -> void:
	if banidos.has(pid) or pid == me:
		return
	var now := _ms()
	var u: Dictionary = _ult.get(pid, {})
	if now - int(u.get(tipo, -999999)) < 2000:
		return                                    # no máximo 1 ponto de cada tipo a cada 2 s
	u[tipo] = now
	_ult[pid] = u
	var p := maxf(0.0, float(pontos.get(pid, 0.0)) - float(now - int(_pts_t.get(pid, now))) / float(BAIXA))
	p += float(PESO.get(tipo, 1.0))
	pontos[pid] = p
	_pts_t[pid] = now
	_reg(tipo, pid, info)
	if p >= LIMITE and not _suspeitos.has(pid):
		# sem prova assinada não tira ninguém da partida: avisos atrasados de quem está com internet ruim juntam
		# pontos e o jogador honesto sumia (invisível, morto no mapa, rodada do Contra Squad acabando). Só denuncia
		_suspeitos[pid] = true
		_reg("SUSPEITO", pid, tipo)
		if on_suspeito.is_valid():
			on_suspeito.call(pid)

## comprovado pela assinatura dele: banimento com prova (chave ainda nova: a prova espera; sem assinatura: pontos)
func _certeza(pid: String, sg: int, motivo: String, provas: Array) -> void:
	if sg != 1:
		_indicio(pid, motivo)
		return
	if _madura(pid):
		_ban(pid, motivo, provas, true)
		return
	if not conflito.has(pid) and not _pend.has(pid) and not _certos.has(pid):
		_pend[pid] = [motivo, provas]
		_reg("prova guardada", pid, motivo)
	_indicio(pid, motivo)

## tira o jogador da partida (para mim). certeza = trapaça comprovada pela assinatura dele (a prova vai para a sala)
func _ban(pid: String, motivo: String, provas: Array, certeza: bool) -> void:
	if pid == me or pid == "":
		return
	if certeza and not _madura(pid):
		certeza = false
	if banidos.has(pid) and (not certeza or _certos.has(pid)):
		return
	banidos[pid] = motivo
	if certeza:
		_certos[pid] = true
		_pend.erase(pid)
	_reg("BANIDO", pid, motivo + (" (prova)" if certeza else ""))
	if on_ban.is_valid():
		on_ban.call(pid, motivo, provas if certeza else [], certeza)

## 1x por segundo (match_net): prova guardada vira banimento quando a chave do jogador passa a valer
func tick() -> void:
	for pid in _pend.keys():
		if conflito.has(pid) or _certos.has(pid):
			_pend.erase(pid)
		elif _madura(pid):
			var p: Array = _pend[pid]
			_ban(pid, String(p[0]), p[1], true)
	# teto do atalho do _relogio de novo, com todos os "dv" que estão nas fichas agora (velhos também: a hora do
	# aparelho pode voltar). Só aperta o atalho; o resultado do _relogio não depende dele
	var maior := 0.0             # (não "teto": é o nome da função dos tetos de dano)
	for f in _j.values():
		var dv = (f as Dictionary).get("dv")
		if dv is Array:
			maior = maxf(maior, float(dv[1]))
	_dv_teto = maior

# ---------------- tiro de inimigo de verdade em mim ----------------
## false = não vale (não aplicar o dano)
func tiro(from: String, d: Dictionary, raw: String) -> bool:
	if banidos.has(from):
		return false
	var sg := _critico(from, raw, d)
	if sg < 0:
		return false
	var e := _entrada(from)
	if e.is_empty() or not bool(net.is_foe(from)):
		_reg("fora", from, "tiro")
		return false
	var now := _ms()
	var wid := arma_de(String(d.get("by", "")))
	var lista := acertos(d)
	# 1) comprovado: arma que não existe, dano acima do máximo, chumbos demais, cadência impossível
	if not arma_valida(wid):
		_certeza(from, sg, "arma", [raw])
		return false
	var tt := teto(wid)
	if lista.is_empty() or lista.size() > chumbos(wid):
		_certeza(from, sg, "dano", [raw])
		return false
	for it in lista:
		var dv := float(it[0])
		if not (dv >= 0.0 and dv <= tt):
			_certeza(from, sg, "dano", [raw])
			return false
	if sg == 1 and _cadencia(from, wid, lista.size(), int(d.get("_ts", 0)), raw):
		return false
	# 2) indícios (podem ser internet ruim): pelo que ele mesmo assinou
	var j := _ficha(from)
	var am: Array = j.am
	var ult: Dictionary = am[-1] if not am.is_empty() and now - int((am[-1] as Dictionary).t) <= 3000 else {}
	if not ult.is_empty() and bool(ult.d) and int(j.morto) >= 0 and now - int(j.morto) > 2500:
		_indicio(from, "morto")
		return false
	if not ult.is_empty() and int(ult.air) == 1:
		_indicio(from, "aviao")
		return false
	var sp := Vector3(numero(d.get("sx", 0.0), 0.0), numero(d.get("sy", 1.4), 1.4) - 1.4, numero(d.get("sz", 0.0), 0.0))
	if not ult.is_empty():
		var o := _onde(from)
		var tol := (40.0 if bool(o.mov) else 12.0) + (60.0 if bool(o.mov) else 9.0) * float(o.idade)
		var dk := sp.distance_to(o.p)
		if dk > tol:
			_indicio(from, "posicao", "%.0f m" % dk)
			if dk > tol * 3.0:
				return false
	var pl = net.player
	var mp: Vector3 = (pl as Node3D).global_position
	var folga := 8.0 + (pl.velocity as Vector3).length() * 0.8
	var dist := sp.distance_to(mp)
	var alc := alcance(wid)
	if dist > alc + folga:
		_indicio(from, "alcance", "%.0f m" % dist)
		if dist > alc * 1.5 + 40.0:
			return false
	# cadência pelo relógio daqui (internet ruim junta tiros: só ponto)
	j.crd = minf(4.0, float(j.crd) + float(now - int(j.crd_t)) / 1000.0 * 1.3) - custo(wid) * lista.size()
	j.crd_t = now
	if float(j.crd) < -1.0:
		_indicio(from, "cadencia")
	if dist > 3.0 and dist < 150.0 and _parede(sp + Vector3(0, 1.4, 0), mp) and _parede_longa(sp + Vector3(0, 1.4, 0)):
		_indicio(from, "parede")
	return true

## e eu já estava atrás da parede havia mais de 1,2 s no meu aparelho (match_net.escondido_longo): internet ruim não
## explica. Antes contava ponto a cada tiro atrasado que chegava logo depois de eu entrar atrás da parede, e com o tempo
## tirava da partida (para mim) quem só tinha internet ruim
func _parede_longa(o: Vector3) -> bool:
	return not net.has_method("escondido_longo") or bool(net.call("escondido_longo", o))

## cadência pelo relógio de quem atirou (assinado): acertos demais em 2 s = arma alterada. true = não vale
func _cadencia(from: String, wid: String, n: int, ts: int, raw: String) -> bool:
	var tiros: Array = _ficha(from).tiros
	tiros.append([ts, custo(wid), n, raw, chumbos(wid), voo(wid)])
	if tiros.size() > 150:
		tiros.pop_front()
	var r := _conta_cadencia(tiros, ts)
	if r.is_empty():
		return false
	_certeza(from, 1, "cadencia", r)
	return true

## [] = cadência possível; senão as provas (mensagens da janela)
static func _conta_cadencia(tiros: Array, ts: int) -> Array:
	var soma := 0
	var cmin := 99.0
	var pmax := 1
	var vmax := 0.0
	var provas := []
	for t in tiros:
		if int(t[0]) > ts - 2000 and int(t[0]) <= ts:
			soma += int(t[2])
			cmin = minf(cmin, float(t[1]))
			pmax = maxi(pmax, int(t[4]))
			vmax = maxf(vmax, float(t[5]) if (t as Array).size() > 5 else 0.0)
			provas.append(t[3])
	if float(soma) > ((2.0 + vmax) / maxf(cmin, 0.01) + pmax) * 1.3 + 2.0:
		return provas.slice(maxi(0, provas.size() - 60))
	return []

## parede entre quem atirou e eu (cabeça, peito e pernas tapados). Olha também de 35 cm mais alto: a arma de quem
## está em pé sai acima do ponto enviado, e os muros de 1,5 m tapam a linha mais baixa num tiro limpo por cima
func _parede(o: Vector3, mp: Vector3) -> bool:
	var pl = net.player
	if not (pl is Node3D) or not (pl as Node3D).is_inside_tree():
		return false
	var sp := (pl as Node3D).get_world_3d().direct_space_state
	var ex: Array[RID] = []
	if pl is CollisionObject3D:
		ex.append((pl as CollisionObject3D).get_rid())
	var vh = pl.get("veh")
	if vh != null and is_instance_valid(vh) and vh is CollisionObject3D:
		ex.append((vh as CollisionObject3D).get_rid())
	for oo in [o, o + Vector3(0, 0.35, 0)]:
		for h in [1.6, 1.1, 0.4]:
			var q := PhysicsRayQueryParameters3D.create(oo, mp + Vector3(0, h, 0))
			q.exclude = ex
			if sp.intersect_ray(q).is_empty():
				return false
	return true

## acertei um inimigo de verdade (conta do "imortal"): [ms, dano, número do meu aviso (-1 = sem), de onde ele confere
## se me via (match_net._escondido), relógio dele na última amostra assinada que eu tinha, relógio dele na recusa
## (-1 = não recusou), 0 = falta conferir / 1 = a recusa confere / -1 = não confere, ms que essa amostra já estava
## aqui]. Sem a chave dele não confiro o aviso de recusa ("pvx"): o tiro fica fora da conta (sem a chave também não
## tenho as amostras assinadas que a conta pede)
func meu_dano(pid: String, dv: float, q := -1, og: Array = []) -> void:
	if q >= 0 and not chaves.has(pid):
		return
	var j := _ficha(pid)
	var am: Array = j.am
	var ts0 := -1
	var a := 0
	if not am.is_empty():
		ts0 = int((am[-1] as Dictionary).ts)
		a = maxi(_ms() - int((am[-1] as Dictionary).t), 0)
	var x := [_ms(), dv, q, og, ts0, -1, 0, a]
	var l: Array = j.dano
	l.append(x)
	var pq: Dictionary = j.get("pq", {})
	if q >= 0:
		pq[q] = x
		j["pq"] = pq
	if l.size() > 200:
		pq.erase(int((l.pop_front() as Array)[2]))

# ---------------- tiro meu que ele recusou atrás da parede ("pvx") ----------------
## ms: tiro meu só entra na conta do "imortal" depois disso, no meu relógio e no dele (o aviso de recusa dele chegar,
## também quando os estados e os avisos dele chegam juntos depois da internet dele parada)
const PVX_ESPERA := 2500
const PVX_ATRASO := 5000        # ms: a recusa vem até isso depois da última amostra dele que eu tinha (mais a idade dela)
const PVX_ANTES := 1500         # ms: confere as amostras assinadas dele de PVX_ANTES antes da recusa...
const PVX_DEPOIS := 1000        # ms: ...até PVX_DEPOIS depois (quem entra atrás da parede costuma ficar lá)
const PVX_AVISOS := 200         # avisos dele em 2 s, no máximo (~17/s na arma mais rápida: 8 s deles juntos ainda cabem)
const PVX_TIROS := 128          # tiros num aviso, no máximo (depois da internet parada chegam muitos juntos)

## ele avisou que recusou tiros meus porque já estava atrás da parede (assinado, match_net._pvx_add: "q" os números dos
## meus avisos, "t" o relógio dele na recusa). Só marca a recusa no tiro: a conta é no "imortal" (_recusa_ok). Sem a
## assinatura dele, assinatura errada ou repetida: jogado fora (ninguém avisa no lugar dele, e aviso falso não gasta a
## conta dele). Passou de PVX_AVISOS em 2 s ou de PVX_TIROS num aviso: o resto é jogado fora. Nunca dá ponto
func recusa(from: String, d: Dictionary, raw: String) -> void:
	if banidos.has(from) or _critico(from, raw, d) != 1:
		return
	var j := _ficha(from)
	var now := _ms()
	var rv: Array = j.get("pvx", [])
	while not rv.is_empty() and now - int(rv[0]) > 2000:
		rv.pop_front()
	if rv.size() >= PVX_AVISOS:
		return
	rv.append(now)
	j["pvx"] = rv
	var l = d.get("q")
	var rf := numero(d.get("t"), -1.0)
	if not (l is Array) or rf < 0.0 or rf > 1.0e15:
		return                                      # (número enorme no int() dá qualquer coisa)
	var r := int(rf)
	var pq: Dictionary = j.get("pq", {})
	for k in mini((l as Array).size(), PVX_TIROS):
		var x = pq.get(int(numero(l[k], -1.0)))
		if x is Array and int(x[5]) < 0 and now - int(x[0]) < 8000:
			x[5] = r

## a recusa confere? 1 = sim (o dano sai da conta do "imortal"), -1 = não (conta), 0 = falta conferir (fica fora da
## conta por enquanto). Relógio: depois da última amostra dele que eu tinha no tiro e até PVX_ATRASO depois (mais o
## tempo que ela já estava aqui: estados dele parados). Lugar: as amostras assinadas dele perto da recusa, com a mesma
## conta dos raios dele (match_net.ve_de, das origens do meu aviso): uma tapada já confere. Só não confere com 2 ou
## mais que me deixavam ver, uma delas depois da recusa. Só confere com amostra dele de PVX_DEPOIS depois da recusa
## (antes disso fica fora da conta). Na dúvida confere (sem amostras perto, veículo, no ar): errar aqui tiraria da
## partida quem só se escondeu
func _recusa_ok(j: Dictionary, x: Array) -> int:
	var r := int(x[5])
	var ts0 := int(x[4])
	if ts0 >= 0 and (r <= ts0 or r > ts0 + int(x[7]) + PVX_ATRASO):
		return -1
	var og: Array = x[3]
	if og.is_empty() or net == null or not net.has_method("ve_de"):
		return 1
	var am: Array = j.am
	if am.is_empty() or int((am[-1] as Dictionary).ts) < r + PVX_DEPOIS:
		return 0                                    # ainda vem amostra dele de depois da recusa
	var viu := 0
	var depois := false
	for s in am:
		if int(s.ts) < r - PVX_ANTES or int(s.ts) > r + PVX_DEPOIS or int(s.vh) >= 0 or int(s.air) != 0 \
				or bool(s.fl) or bool(s.d):
			continue
		var top: float = 0.75 if bool(s.dn) else [1.58, 1.15, 0.45][clampi(int(s.get("st", 0)), 0, 2)]
		var v := int(net.call("ve_de", og, s.p, top))
		if v < 0:
			return 0                                # raios demais neste quadro: confere na próxima amostra
		if v == 0:
			return 1
		viu += 1
		depois = depois or int(s.ts) >= r
	return -1 if viu >= 2 and depois else 1


# ---------------- estado dos outros (10x por segundo; 1 em cada 5 assinado) ----------------
## false = não usar (banido, ou alguém se passando por ele)
func estado(pid: String, m: Dictionary, raw: String) -> bool:
	if banidos.has(pid):
		return false
	var j := _ficha(pid)
	var now := _ms()
	var w := String(m.get("w", ""))
	(j.w as Dictionary)["soco" if w == "" else w] = now
	if int(m.get("vh", -1)) >= 0:
		j.vh_ms = now
	if not m.has("_sg"):
		return true
	var sg := assinatura(pid, raw, m)
	if sg < 0:
		return false
	if sg == 0:
		return true
	var a := _amostra(m)
	a["t"] = now
	a["raw"] = raw
	if float(a.hp) > VIDA_MAX + 0.5 or float(a.dhp) > VIDA_MAX + 0.5:
		_certeza(pid, 1, "vida", [raw])
		return false
	var am: Array = j.am
	if not am.is_empty() and int(a.ts) <= int((am[-1] as Dictionary).ts):
		return true                                # fora de ordem: não entra na conta
	am.append(a)
	if am.size() > 40:
		am.pop_front()
	if bool(a.d):
		if int(j.morto) < 0:
			j.morto = now
	else:
		j.morto = -1
	_relogio(pid, a)
	if _movimento(pid, a):
		return false
	_voo(pid, a)
	_imortal(pid)
	return true

static func _amostra(m: Dictionary) -> Dictionary:
	# o que chegou pela rede é lido com cuidado: float()/int()/bool() em nulo ou lista fecham o APK de lançamento
	return {"ts": int(numero(m.get("_ts", 0), 0.0)), "p": Vector3(numero(m.get("x", 0), 0.0), numero(m.get("y", 0), 0.0),
		numero(m.get("z", 0), 0.0)), "d": _sim(m.get("d")), "dn": _sim(m.get("dn")), "air": int(numero(m.get("air", 0), 0.0)),
		"vh": int(numero(m.get("vh", -1), -1.0)), "fl": _sim(m.get("fl")), "tp": int(numero(m.get("tp", 0), 0.0)),
		"hp": numero(m.get("hp", 100), 100.0), "dhp": numero(m.get("dhp", 0), 0.0), "sn": int(numero(m.get("sn", -1), -1.0)),
		"nv": int(numero(m.get("nv", 0), 0.0)) != 0, "st": clampi(int(numero(m.get("st"), 0.0)), 0, 2)}

## sim/não que chegou pela rede (true ou número diferente de 0)
static func _sim(x) -> bool:
	return (x is bool and x) or ((x is int or x is float) and x != 0)

## o jogo mudou ele de lugar de propósito (ou está em veículo/perto de um, no ar, morto, caído, atropelado)?
## Também não conta: abaixo do nível do mar (nadando, mergulhando ou caído embaixo do mapa, de onde o jogo tira) e
## subida/descida grande entre as duas amostras (caindo, ou o jogo pondo de volta no chão). O jogo nunca bane pelo
## erro dele mesmo (antes: quem caía no limbo e era posto de volta podia ser banido por "teleporte")
static func _desculpa(a: Dictionary, b: Dictionary) -> bool:
	var pa: Vector3 = a.p
	var pb: Vector3 = b.p
	return bool(a.d) != bool(b.d) or int(a.air) != int(b.air) or int(a.vh) != int(b.vh) or int(a.tp) != int(b.tp) \
		or bool(a.dn) != bool(b.dn) or bool(a.fl) or bool(b.fl) or bool(a.d) or bool(b.d) or int(b.air) != 0 \
		or int(b.vh) >= 0 or bool(a.nv) or bool(b.nv) or pa.y < ABAIXO_Y or pb.y < ABAIXO_Y \
		or absf(pb.y - pa.y) > QUEDA_M

## dois teleportes comprovam a trapaça (um só pode ser erro do jogo): cada um entre duas amostras seguidas, o 2º pelo
## menos TELEPORTE_ENTRE depois do 1º e para um lugar novo (indo e voltando entre os mesmos lugares não conta)
static func _dois_teleportes(a1: Dictionary, b1: Dictionary, a2: Dictionary, b2: Dictionary) -> bool:
	for par in [[a1, b1], [a2, b2]]:
		if not _seguidas(par[0], par[1]) or _desculpa(par[0], par[1]) or not _e_teleporte(par[0], par[1]):
			return false
	if int(a2.sn) < int(b1.sn) or int(a2.ts) - int(b1.ts) < TELEPORTE_ENTRE:
		return false
	var d2: Vector3 = b2.p
	return d2.distance_to(a1.p) > TELEPORTE_LONGE and d2.distance_to(b1.p) > TELEPORTE_LONGE

## duas amostras assinadas seguidas (número de estado de 5 em 5, relógio andando)
static func _seguidas(a: Dictionary, b: Dictionary) -> bool:
	return int(a.sn) >= 0 and int(b.sn) - int(a.sn) == 5 and int(b.ts) > int(a.ts)

static func _horiz(a: Dictionary, b: Dictionary) -> float:
	var pa: Vector3 = a.p
	var pb: Vector3 = b.p
	return Vector2(pb.x - pa.x, pb.z - pa.z).length()

## teleporte: muito longe entre duas amostras seguidas (até 1,5 s)
static func _e_teleporte(a: Dictionary, b: Dictionary) -> bool:
	var dts := float(int(b.ts) - int(a.ts)) / 1000.0
	return dts > 0.0 and dts <= 1.5 and _horiz(a, b) > TELEPORTE_M

## m/s a pé entre duas amostras (-1 = janela fora de 1,5 a 8 s)
static func _vel(a: Dictionary, b: Dictionary) -> float:
	var dts := float(int(b.ts) - int(a.ts)) / 1000.0
	if dts < 1.5 or dts > 8.0:
		return -1.0
	return _horiz(a, b) / dts

## velocidade e teleporte pelo relógio dele: só amostras assinadas seguidas, sem motivo do jogo no meio. true = trapaça
func _movimento(pid: String, b: Dictionary) -> bool:
	var j := _ficha(pid)
	var run: Array = j.run
	if run.is_empty():
		run.append(b)
		return false
	var a: Dictionary = run[-1]
	if _desculpa(a, b) or not _seguidas(a, b) or _veiculo_perto(b.p, 8.0):
		run.clear()
		run.append(b)
		return false
	run.append(b)
	if run.size() > 20:
		run.pop_front()
	if _e_teleporte(a, b):
		# um teleporte só vira ponto (pode ser erro do jogo); com outro comprovado antes (_dois_teleportes), banimento
		var tl: Array = j.get("tele", [])
		var prova := []
		for par in tl:
			if _dois_teleportes(par[0], par[1], a, b):
				prova = [(par[0] as Dictionary).raw, (par[1] as Dictionary).raw, a.raw, b.raw]
				break
		tl.append([a, b])
		if tl.size() > 6:
			tl.pop_front()
		j["tele"] = tl
		run.clear()
		run.append(b)
		if prova.is_empty():
			_indicio(pid, "salto", "%.0f m" % _horiz(a, b))
			return false
		_certeza(pid, 1, "teleporte", prova)
		return true
	# de cada amostra da sequência (até 8 s atrás, 1,5 s no mínimo) até agora: qualquer trecho acima do limite é
	# trapaça (correr rápido só um pouco, parado antes, não some na média). Ponto: pelo trecho mais longo, como antes
	var longo := -1.0
	var bts := int(b.ts)
	var bp: Vector3 = b.p
	for i in run.size() - 1:
		var s: Dictionary = run[i]
		# a conta de _vel/_horiz escrita aqui (mesmas operações na mesma ordem: mesmo número), sem 2 chamadas por amostra.
		# continue (não break) fora da janela: relógio assinado absurdo estoura a subtração e não pode pular as outras
		var dts := float(bts - int(s.ts)) / 1000.0
		if dts < 1.5 or dts > 8.0:
			continue
		var sp: Vector3 = s.p
		var v := Vector2(bp.x - sp.x, bp.z - sp.z).length() / dts
		if v > RAPIDO:
			var pv := []
			for k in range(i, run.size()):
				pv.append((run[k] as Dictionary).raw)
			_certeza(pid, 1, "velocidade", pv)
			run.clear()
			run.append(b)
			return true
		if longo < 0.0:
			longo = v
	if longo > RAPIDO_IND:
		_indicio(pid, "velocidade", "%.1f m/s" % longo)
	return false

func _veiculo_perto(p: Vector3, r: float) -> bool:
	var par = net.get_parent() if net is Node else null
	var V = par.get("vehicles") if par else null
	if V == null:
		return false
	for v in V.list:
		if is_instance_valid(v) and (v as Node3D).global_position.distance_to(p) < r:
			return true
	return false

## relógio acelerado (speed hack): o relógio dele anda mais rápido que a hora de verdade. Ponto (a conta é daqui), e só
## se continuar adiantando: internet que melhorou de uma vez não continua adiantando, e a minha própria internet (ou o
## meu aparelho) adianta todos os outros juntos
func _relogio(pid: String, a: Dictionary) -> void:
	var t := _hora_ms()
	var dz := t - _ms()
	if not _dz_ok or absi(dz - _dz) > 2000:
		if _dz_ok:
			for f in _j.values():
				(f as Dictionary).erase("r0")       # este aparelho parou (tela desligada) ou mudou a hora: recomeça
		_dz = dz
		_dz_ok = true
	var j := _ficha(pid)
	var off := t - int(a.ts)                       # menor atraso visto = diferença dos relógios
	if not j.has("r0"):
		j["r0"] = off
		j["r0_t"] = t
		j["rw"] = []
		j.erase("rd")
		j.erase("dv")
		return
	if t - int(j.r0_t) < 10000:
		j.r0 = mini(int(j.r0), off)
		return
	var rw: Array = j.rw
	rw.append([t, off])
	while not rw.is_empty() and t - int(rw[0][0]) > 10000:
		rw.pop_front()
	var mn := off
	for x in rw:
		mn = mini(mn, int(x[1]))
	var bruta := float(mn - int(j.r0)) / 1000.0   # negativo = o relógio dele anda mais rápido que o tempo
	j["dv"] = [t, bruta]
	_dv_teto = maxf(_dv_teto, bruta)
	var dur := float(t - int(j.r0_t)) / 1000.0
	var lim := -(3.0 + 0.08 * dur)
	# _deriva_comum dá 0 ou o "dv" de outro, e os dois ficam <= _dv_teto: se nem com o teto passa do limite, a conta
	# inteira também não passaria (mesmo resultado, sem percorrer todas as fichas a cada estado assinado)
	if dur < 20.0 or bruta - _dv_teto >= lim:
		return
	var deriva := bruta - _deriva_comum(pid, t)
	if deriva >= lim:
		return
	var rd = j.get("rd")                           # [quando, deriva]: a última vez que passou do limite
	if not (rd is Array):
		j["rd"] = [t, deriva]
	elif t - int(rd[0]) >= 20000:
		if deriva < float(rd[1]) - 1.0:            # adiantou mais 1 s em 20 s (5% ou mais): relógio acelerado
			_indicio(pid, "relogio", "%.1f s em %.0f s" % [deriva, dur])
		j["rd"] = [t, deriva]

## o quanto os relógios dos OUTROS adiantaram juntos (a minha internet ou o meu aparelho). Sem 2 outros: 0
func _deriva_comum(pid: String, t: int) -> float:
	var l := []
	for k in _j:
		if String(k) != pid:
			var dv = (_j[k] as Dictionary).get("dv")
			if dv is Array and t - int(dv[0]) < 5000:
				l.append(float(dv[1]))
	if l.size() < 2:
		return 0.0
	l.sort()
	return float(l[int(l.size() / 2.0)])

## a pé, parado no ar bem acima do chão por 5 s (só perto de mim, onde o cenário está carregado): ponto
func _voo(pid: String, a: Dictionary) -> void:
	var j := _ficha(pid)
	var p: Vector3 = a.p
	if bool(a.d) or bool(a.dn) or bool(a.fl) or int(a.air) != 0 or int(a.vh) >= 0 or bool(a.nv) or not _no_ar(p):
		j.voo = -1
		return
	if int(j.voo) < 0:
		j.voo = int(a.ts)
		j["voo_y"] = p.y
		return
	if absf(p.y - float(j.voo_y)) > 3.0:
		j.voo = int(a.ts)                           # caindo ou subindo: recomeça
		j.voo_y = p.y
		return
	if int(a.ts) - int(j.voo) >= 5000:
		_indicio(pid, "voo", "%.0f m" % p.y)

func _no_ar(p: Vector3) -> bool:
	var pl = net.player
	var m = net.get("main")
	var w = m.get("world") if m else null
	if not (pl is Node3D) or not (pl as Node3D).is_inside_tree() or w == null or not w.has_method("ground"):
		return false
	if (pl as Node3D).global_position.distance_to(p) > 250.0:
		return false
	if p.y - float(w.ground(p.x, p.z)) < 20.0:
		return false
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 4.0, 0))
	return (pl as Node3D).get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## "imortal": levou muito dano meu e a vida dele não desce (só ponto: meu tiro pode não ter chegado). Tiro com número
## (versão que conhece o "pvx") só conta depois de PVX_ESPERA (no meu relógio e no dele: depois da internet dele parada,
## os estados e os avisos chegam juntos, na ordem) e não conta quando ele avisou que recusou porque já estava atrás da
## parede e as amostras assinadas dele confirmam (_recusa_ok; enquanto falta conferir, também não)
func _imortal(pid: String) -> void:
	var j := _ficha(pid)
	var now := _ms()
	var soma := 0.0
	for x in j.dano:
		if now - int(x[0]) < 8000 and now - int(x[0]) > 1000:
			soma += float(x[1])
	if soma < 400.0:
		return
	var n := 0
	for s in j.am:
		if now - int(s.t) < 8000:
			if float(s.hp) < 90.0 or bool(s.dn) or bool(s.d):
				return
			n += 1
	if n < 4:
		return
	soma = 0.0
	var ult := int((j.am[-1] as Dictionary).ts)
	for x in j.dano:
		var idade := now - int(x[0])
		if idade >= 8000 or idade <= 1000:
			continue
		if int(x[2]) >= 0:
			if idade < PVX_ESPERA or (int(x[4]) >= 0 and ult < int(x[4]) + int(x[7]) + PVX_ESPERA):
				continue                            # o aviso de recusa dele ainda pode estar chegando
			if int(x[5]) >= 0:
				if int(x[6]) == 0:
					x[6] = _recusa_ok(j, x)
				if int(x[6]) >= 0:
					continue                        # recusou porque já estava atrás da parede (ou falta conferir)
		soma += float(x[1])
	if soma >= 400.0:
		_indicio(pid, "imortal", "%.0f de dano" % soma)

# ---------------- bots, loot, granadas, veículos ----------------
## quem rodava os bots até agora há pouco (aviso atrasado dele ainda vale)
func _host_recente(pid: String) -> bool:
	return pid == _host_ant and _ms() - _host_ant_ms < 10000      # (antes 3 s: com a fila do servidor, avisos dele chegam depois)

func _do_host(pid: String) -> bool:
	return pid == String(net.host) or _host_recente(pid)

## pacote dos bots: troca de quem roda só para alguém desta partida, assinado por ele e sem pular épocas
func bot_snap(hh: String, ep: int, raw: String, d: Dictionary) -> bool:
	if banidos.has(hh):
		return false
	if _critico(hh, raw, d) < 0:
		return false
	var host := String(net.host)
	if hh == host and ep == int(net.epoch):
		return true
	if hh != me and not participa(hh):
		_reg("fora", hh, "bots")
		return false
	# época muito à frente da minha: só conta quando a minha está em dia. Voltando para a partida (CONTINUAR) a minha
	# começa do zero, e logo depois da internet voltar eu posso ter perdido trocas: antes eu recusava todo pacote de
	# quem roda a partida, ele ficava parado (e morto) para mim e ainda virava suspeito
	var velha: bool = (bool(net.get("em_volta")) and not bool(net.get("_vb_ok"))) or _ms() - int(net.get("_volta_rede_ms")) < 15000
	if ep > int(net.epoch) + 3 and not velha:
		_indicio(hh, "host", "época %d > %d" % [ep, int(net.epoch)])
		return false
	if hh != host:
		_host_ant = host
		_host_ant_ms = _ms()
	return true

## um bot me acertou: só de quem roda os bots, assinado, com dano de bot possível
func bot_hit(from: String, d: Dictionary, raw: String) -> bool:
	if banidos.has(from):
		return false
	var sg := _critico(from, raw, d)
	if sg < 0:
		return false
	if not _do_host(from):
		_reg("fora", from, "hit")
		return false
	var dv := numero(d.get("d", 0.0), INF)               # não é número: dano impossível (float() em nulo fechava o APK)
	if not (dv >= 0.0 and dv <= BOT_TETO):
		_certeza(from, sg, "dano_bot", [raw])
		return false
	return true

## abate de bot (crédito): só de quem roda os bots
func bot_kill(from: String, d: Dictionary, raw: String) -> bool:
	if banidos.has(from) or _critico(from, raw, d) < 0:
		return false
	if not _do_host(from):
		_reg("fora", from, "kill")
		return false
	return true

## parceiro acertou um bot (eu rodo os bots): dano possível de arma
func bot_dano(from: String, d: Dictionary, raw: String) -> bool:
	if banidos.has(from) or _critico(from, raw, d) < 0 or not participa(from):
		return false
	var dv := numero(d.get("d", 0.0), INF)
	if not (dv >= 0.0 and dv <= teto("sniper_material_west")):
		_indicio(from, "bots", "%.0f" % dv)
		return false
	var l = d.get("l")
	if l != null:
		# chumbos do mesmo tiro num aviso só: no máximo 16, cada um com dano possível
		if not (l is Array) or (l as Array).size() > 16:
			_indicio(from, "bots", "lista")
			return false
		for x in l:
			var xv := numero((x as Array)[0], INF) if x is Array and (x as Array).size() >= 2 else INF
			if not (xv >= 0.0 and xv <= teto("sniper_material_west")):
				_indicio(from, "bots", "%.0f" % xv)
				return false
	return true

## fui atropelado: de quem roda os bots (bot dirigindo) ou de quem está num veículo perto de mim
func atropelo(from: String, d: Dictionary, raw: String) -> bool:
	if banidos.has(from) or _critico(from, raw, d) < 0:
		return false
	if _do_host(from):
		return true
	var o := _onde(from)
	if o.is_empty():
		_reg("fora", from, "pfl")
		return false
	var mp: Vector3 = (net.player as Node3D).global_position
	var kp: Vector3 = o.p
	var no_veiculo := bool(o.mov) or _ms() - int(_ficha(from).vh_ms) < 3000
	if not no_veiculo or kp.distance_to(mp) > 60.0:
		_indicio(from, "atropelo", "%.0f m" % kp.distance_to(mp))
		return false
	return true

## item novo no chão: de quem roda os bots (bot, caixa) ou perto de quem largou
func loot_drop(from: String, d: Dictionary) -> bool:
	if banidos.has(from):
		return false
	var key := String(d.get("key", ""))
	var n := int(d.get("n", 1))
	if key == "" or key.length() > 64 or n <= 0 or n > 2000:
		return false
	if _do_host(from):
		return true
	if not participa(from):
		return false
	var p = d.get("p")
	if not (p is Array) or (p as Array).size() < 3:
		return false
	var lp := Vector3(float(p[0]), float(p[1]), float(p[2]))
	var o := _onde(from)
	var kp: Vector3 = o.p if not o.is_empty() else lp
	var lim := 25.0 + (40.0 if not o.is_empty() and bool(o.mov) else 0.0)
	if lp.distance_to(kp) > lim:
		_indicio(from, "loot", "%.0f m" % lp.distance_to(kp))
		return false
	return true

## alguém pegou um item do chão (some para todos): muitos de uma vez = aspirador de loot
func loot_pega(from: String) -> bool:
	if banidos.has(from) or not participa(from):
		return false
	var l: Array = _ficha(from).lt
	var now := _ms()
	l.append(now)
	while not l.is_empty() and now - int(l[0]) > 10000:
		l.pop_front()
	if l.size() > 40:
		_indicio(from, "loot", "%d em 10 s" % l.size())
		return false
	return true

## granada: saiu da mão perto de quem jogou; estourou perto de onde saiu (ou de quem jogou)
func granada(from: String, d: Dictionary, boom: bool, raw: String) -> bool:
	if banidos.has(from) or _critico(from, raw, d) < 0 or not participa(from):
		return false
	var p = d.get("p")
	if not (p is Array) or (p as Array).size() < 3:
		return false
	var gp := Vector3(float(p[0]), float(p[1]), float(p[2]))
	var o := _onde(from)
	var kp: Vector3 = o.p if not o.is_empty() else gp
	var andando := not o.is_empty() and bool(o.mov)
	var j := _ficha(from)
	var g := int(d.get("g", 0))
	var now := _ms()
	if not boom:
		# no veículo (helicóptero a até 52 m/s) a última amostra assinada pode ter quase 1 s: folga pela idade dela, como em tiro()
		if gp.distance_to(kp) > ((40.0 + 60.0 * float(o.get("idade", 0.0))) if andando else 15.0):
			_indicio(from, "granada", "saiu a %.0f m" % gp.distance_to(kp))
			return false
		var ng: Array = j.ng
		ng.append(now)
		while not ng.is_empty() and now - int(ng[0]) > 10000:
			ng.pop_front()
		if ng.size() > 6:
			_indicio(from, "granada", "%d em 10 s" % ng.size())
			return false
		(j.nd as Dictionary)[g] = [now, gp]
		return true
	var x = (j.nd as Dictionary).get(g)
	var ref: Vector3 = x[1] if x is Array else kp
	if gp.distance_to(ref) > (300.0 if andando else 90.0):
		_indicio(from, "granada", "estourou a %.0f m" % gp.distance_to(ref))
		return false
	return true

## veículo explodiu lá: de alguém da partida, poucos por vez; o meu veículo só de quem está a um tiro de distância
func veiculo_boom(from: String, i: int, raw: String, d: Dictionary) -> bool:
	if banidos.has(from) or _critico(from, raw, d) < 0 or not participa(from):
		return false
	var l: Array = _ficha(from).vb
	var now := _ms()
	l.append(now)
	while not l.is_empty() and now - int(l[0]) > 10000:
		l.pop_front()
	if l.size() > 4:
		_indicio(from, "veiculo", "%d em 10 s" % l.size())
		return false
	var pl = net.player
	var vh = pl.get("veh") if pl else null
	var par = net.get_parent() if net is Node else null
	var V = par.get("vehicles") if par else null
	if vh != null and V != null and (V.list as Array).find(vh) == i:
		var o := _onde(from)
		var kp: Vector3 = o.p if not o.is_empty() else Vector3(1e6, 0, 0)
		var dk := kp.distance_to((pl as Node3D).global_position)
		if dk > 700.0:
			_indicio(from, "veiculo", "meu veículo, a %.0f m" % dk)
			return false
	return true

## saiu da partida: só ele mesmo (assinado)
func saida(from: String, d: Dictionary, raw: String) -> bool:
	return _critico(from, raw, d) >= 0

## mensagem simples de alguém da partida (curtida, loot...)
func simples(from: String) -> bool:
	return not banidos.has(from) and participa(from)

# ---------------- aviso de banimento (com a prova) ----------------
## cada um confere sozinho. 1 = sou eu e a prova é minha (me banir), 2 = outro jogador comprovado, 0 = não vale
func aviso_ban(from: String, d: Dictionary, raw: String) -> int:
	if banidos.has(from) or _critico(from, raw, d) != 1 or not participa(from):
		return 0
	var alvo := String(d.get("to", ""))
	var motivo := String(d.get("m", ""))
	var pv = d.get("pv")
	if alvo == "" or not (pv is Array) or (pv as Array).is_empty() or (pv as Array).size() > 80:
		return 0
	var k: CryptoKey = null
	if alvo == me:
		k = ASS.chave_de(ASS.chave_publica())
	elif _madura(alvo):
		k = (chaves[alvo] as Array)[0]
	if k == null:
		return 0
	if not reconfere(motivo, pv, k):
		_reg("prova falsa", from, motivo)
		return 0
	if alvo == me:
		_reg("EU BANIDO", me, motivo)
		return 1
	if not banidos.has(alvo):
		banidos[alvo] = motivo
		_reg("BANIDO", alvo, motivo + " (prova de " + from + ")")
		if on_ban.is_valid():
			on_ban.call(alvo, motivo, [], false)
	return 2

## confere a prova sozinho: assinatura de quem foi acusado + a mesma conta de novo
func reconfere(motivo: String, pv: Array, k: CryptoKey) -> bool:
	var msgs := []
	for r in pv:
		if not (r is String) or ASS.confere(String(r), k) != 1:
			return false
		var m = JSON.parse_string(String(r))
		if not (m is Dictionary) or String((m as Dictionary).get("_mt", "")) != tag:
			return false
		msgs.append(m)
	if msgs.is_empty():
		return false
	var d: Dictionary = msgs[0]
	match motivo:
		"dano", "arma":
			if String(d.get("k", "")) != "pvp":
				return false
			var wid := arma_de(String(d.get("by", "")))
			if not arma_valida(wid):
				return true
			var l := acertos(d)
			if l.is_empty() or l.size() > chumbos(wid):
				return true
			for it in l:
				var dv := float(it[0])
				if not (dv >= 0.0 and dv <= teto(wid)):
					return true
			return false
		"dano_bot":
			var dv := float(d.get("d", 0.0))
			return String(d.get("k", "")) == "hit" and not (dv >= 0.0 and dv <= BOT_TETO)
		"vida":
			return d.has("x") and (float(d.get("hp", 0)) > VIDA_MAX + 0.5 or float(d.get("dhp", 0)) > VIDA_MAX + 0.5)
		"cadencia":
			var tiros := []
			var ult := -1
			var vistos := {}
			for m in msgs:
				var md: Dictionary = m
				var q := int(md.get("_q", -1))
				if String(md.get("k", "")) != "pvp" or vistos.has(q):
					return false
				vistos[q] = true
				var wid := arma_de(String(md.get("by", "")))
				var ts := int(md.get("_ts", 0))
				tiros.append([ts, custo(wid), acertos(md).size(), "", chumbos(wid), voo(wid)])
				ult = maxi(ult, ts)
			return not _conta_cadencia(tiros, ult).is_empty()
		"teleporte", "velocidade":
			# teleporte: dois comprovados (4 amostras, _dois_teleportes). A prova antiga de um teleporte só não vale mais
			if (motivo == "teleporte" and msgs.size() != 4) or msgs.size() < 2 or msgs.size() > 20:
				return false
			var am := []
			for m in msgs:
				if not (m as Dictionary).has("x"):
					return false
				am.append(_amostra(m))
			if motivo == "teleporte":
				return _dois_teleportes(am[0], am[1], am[2], am[3])
			for i in range(1, am.size()):
				if not _seguidas(am[i - 1], am[i]) or _desculpa(am[i - 1], am[i]):
					return false
			return _vel(am[0], am[-1]) > RAPIDO
	return false
