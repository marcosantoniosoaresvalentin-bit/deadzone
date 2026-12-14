## RANKING DA TEMPORADA (regras, sem tela; a tela é ranking.gd):
##  - Temporada = a do Passe (battle_pass.gd: 8 semanas, com número e nome). Virou a temporada, os pontos zeram e
##    todo mundo começa de novo em Recruta I.
##  - Pontos: os de ranque de cada partida (match_end.gd: colocação, abates e vitória), somados em
##    Game.profile.rank_pts (só os desta temporada; Game.profile.rank_s = número dela).
##  - Patente da temporada: as 50 patentes do jogo (ranks.gd, Recruta I a Dead Lord V), pelos pontos (NEED).
##  - VAGAS FIXAS: os 10 primeiros que chegam na última patente (Dead Lord V) ficam presos do 1º ao 10º lugar, pela
##    ordem de chegada ("top" = hora em que o aviso saiu pela internet). Os outros ficam por pontos, abaixo deles.
##  - Prêmios (caixas, caixas.gd "rk1".."rk10"): quem ficou numa vaga fixa coleta na hora; as vagas que sobrarem
##    são da classificação final (pontos) e saem quando a temporada acaba. Um prêmio por temporada
##    (Game.profile.rank_got = {temporada: colocação}). Do 11º para baixo não tem prêmio, mas a lista continua.
##  - Só o CLÁSSICO RANQUEADO (Battle Royale) dá pontos e sobe patente (match_end.gd). Na 1ª temporada do jogador a
##    Ranqueada só abre no nível NIVEL_RANQ do Passe (o XP do Passe só vem do Clássico); da temporada seguinte em
##    diante ela fica sempre aberta (pode_ranqueada).
##  - Rede (MQTT, sem servidor próprio): cada jogador publica {n, p, s, top, pic, ...} em dz3d/g1/rank/u/<id>
##    (social.gd publish_rank); quando a temporada vira, o resultado final da que acabou vai para
##    dz3d/g1/rank/f/<temporada>/<id>, e todos conseguem montar a classificação final dela.
extends RefCounted

const BP = preload("res://scripts/battle_pass.gd")
const RANKS = preload("res://scripts/ranks.gd")
const TS = preload("res://scripts/tempo_skin.gd")

const RT := "dz3d/g1/rank/u/"         # ranking da temporada (um por jogador)
const RF := "dz3d/g1/rank/f/"         # resultado final de cada temporada: rank/f/<temporada>/<id>
const FIXAS := 10                     # vagas fixas (e colocações com prêmio)
const MAX := 50                       # Dead Lord V
## pontos para passar da patente n para a n + 1 (índice n - 1): sobe rápido no começo e fica difícil no fim
const NEED := [60, 70, 80, 90, 100, 110, 120, 130, 140, 150, 160, 170, 180, 190, 200, 210, 220, 230, 240, 250,
	260, 270, 280, 290, 300, 320, 340, 360, 380, 400, 420, 440, 460, 480, 500, 530, 560, 590, 620, 650,
	680, 710, 740, 770, 800, 850, 900, 950, 1000]
const ESPERA := 120                   # segundos depois de chegar até a vaga fixa valer (avisos quase juntos)
const NIVEL_RANQ := 10                # nível do Passe que abre a Ranqueada na 1ª temporada do jogador

# ---------------- temporada ----------------
static func temporada() -> int:
	return BP.season_index() + 1

static func nome_temporada(s := 0) -> String:
	var i := (s if s > 0 else temporada()) - 1
	var L: Array = BP.SEASONS_DATA.SEASONS
	return String(L[i % L.size()].name)

## começo e fim da temporada s (hora do mundo, com folga de fuso: a temporada vira à meia-noite do aparelho)
static func inicio(s: int) -> int:
	return BP.EPOCH + (maxi(1, s) - 1) * BP.SEASON_DAYS * 86400 - 14 * 3600

static func fim(s: int) -> int:
	return BP.EPOCH + maxi(1, s) * BP.SEASON_DAYS * 86400 + 14 * 3600

## segundos até a temporada acabar
static func falta() -> int:
	return maxi(0, BP.left())

static func falta_txt() -> String:
	var s := falta()
	return Game.t("%dD %dH %02dMIN") % [s / 86400, (s % 86400) / 3600, (s % 3600) / 60]

# ---------------- patente da temporada ----------------
## pontos para chegar na patente lv (a partir de 0)
static func pts_de(lv: int) -> int:
	var t := 0
	for i in clampi(lv, 1, MAX) - 1:
		t += int(NEED[i])
	return t

static func topo() -> int:
	return pts_de(MAX)

static func nivel(p: int) -> int:
	var lv := 1
	var t := 0
	while lv < MAX and p >= t + int(NEED[lv - 1]):
		t += int(NEED[lv - 1])
		lv += 1
	return lv

static func titulo(p: int) -> String:
	return RANKS.title(nivel(p))

static func cor(p: int) -> Color:
	return RANKS.color(nivel(p))

static func icone(p: int) -> Texture2D:
	return RANKS.icon(nivel(p))

## [pontos dentro da patente, pontos da patente, fração 0..1] (na última: cheia)
static func progresso(p: int) -> Array:
	var lv := nivel(p)
	if lv >= MAX:
		return [0, 0, 1.0]
	var a := p - pts_de(lv)
	var n := int(NEED[lv - 1])
	return [a, n, clampf(float(a) / n, 0.0, 1.0)]

## quanto falta para a última patente (0 = já chegou)
static func falta_topo(p: int) -> int:
	return maxi(0, topo() - p)

# ---------------- quem pode jogar a Ranqueada ----------------
## temporada de uma hora (unix) qualquer
static func temporada_em(t: int) -> int:
	var lt := t + int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return maxi(0, int(floor((lt - BP.EPOCH) / float(BP.SEASON_DAYS * 86400)))) + 1

## temporada em que o jogador começou (fica no perfil, que vai junto com a conta para a nuvem). Perfil que já
## existia antes desta regra: a partida mais antiga do histórico diz desde quando ele joga.
static func primeira() -> int:
	var P: Dictionary = Game.profile
	if int(P.get("temp_1", 0)) <= 0:
		var s := temporada()
		var H = P.get("history", [])
		if H is Array:
			for h in H:
				if h is Dictionary and int(h.get("t", 0)) > 0:
					s = mini(s, temporada_em(int(h.t)))
		P["temp_1"] = maxi(1, s)
	return int(P["temp_1"])

## a Ranqueada está aberta para mim? (1ª temporada: só do nível NIVEL_RANQ do Passe para cima; s = outra temporada
## só no teste)
static func pode_ranqueada(s := 0) -> bool:
	return (s if s > 0 else temporada()) > primeira() or BP.level() >= NIVEL_RANQ

## [nível do Passe agora, nível que precisa] (para a tela de modo e os avisos)
static func falta_ranq() -> Array:
	return [BP.level(), NIVEL_RANQ]

# ---------------- meus pontos ----------------
## confere a temporada dos pontos: virou, guarda o resultado da que acabou (para o prêmio e para publicar) e zera.
## Devolve true se mudou algo.
static func checar() -> bool:
	return virar(temporada())

## põe os pontos na temporada s (separado de checar() para o teste poder virar a temporada)
static func virar(s: int) -> bool:
	var P: Dictionary = Game.profile
	var cur := int(P.get("rank_s", 0))
	if cur == s or (cur > s and s > 0):
		return false                  # mesma temporada, ou o relógio do aparelho voltou: não apaga nada
	if cur <= 0:
		# primeira vez com o ranking por temporada: começa do zero (os pontos antigos ficam guardados)
		if int(P.get("rank_pts", 0)) > 0:
			P["rank_pts_antes"] = int(P.get("rank_pts", 0))
	elif cur < s:
		var H := hist()
		H[str(cur)] = {"p": int(P.get("rank_pts", 0)), "top": int(P.get("rank_top", 0)), "pub": false}
		var ks: Array = H.keys()
		ks.sort_custom(func(a, b): return int(a) > int(b))
		for k in ks.slice(3):
			H.erase(k)
	P["rank_pts"] = 0
	P["rank_top"] = 0
	P["rank_s"] = s
	Game.save()
	return true

## resultados finais guardados: {"temporada": {p, top, pub}}
static func hist() -> Dictionary:
	var P: Dictionary = Game.profile
	if not (P.get("rank_hist") is Dictionary):
		P["rank_hist"] = {}
	return P["rank_hist"]

static func pontos() -> int:
	checar()
	return int(Game.profile.get("rank_pts", 0))

## pontos de uma partida (match_end.gd)
static func ganhar(rp: int) -> void:
	checar()
	var P: Dictionary = Game.profile
	P["rank_pts"] = int(P.get("rank_pts", 0)) + maxi(0, rp)

## chegou na última patente e ainda não avisou: marca a hora agora (chamado só com internet, na hora de publicar)
static func carimbar() -> bool:
	var P: Dictionary = Game.profile
	if int(P.get("rank_top", 0)) > 0 or int(P.get("rank_pts", 0)) < topo():
		return false
	P["rank_top"] = TS.now()
	Game.save()
	return true

## o que vai junto no meu aviso do ranking
static func pub() -> Dictionary:
	checar()
	carimbar()
	var P: Dictionary = Game.profile
	return {"s": temporada(), "p": int(P.get("rank_pts", 0)), "top": int(P.get("rank_top", 0)),
		"lvs": nivel(int(P.get("rank_pts", 0)))}

## resultados finais que ainda não foram publicados: [[temporada, {n, p, top, pic}]]
static func finais_pendentes() -> Array:
	var out := []
	var P: Dictionary = Game.profile
	var H := hist()
	for k in H:
		var h = H[k]
		if h is Dictionary and not bool((h as Dictionary).get("pub", false)):
			out.append([int(k), {"n": String(P.name), "p": int(h.get("p", 0)), "top": int(h.get("top", 0)), "pic": int(P.get("pic", 0)), "s": int(k)}])
	return out

static func final_publicado(s: int) -> void:
	var H := hist()
	if H.get(str(s)) is Dictionary:
		(H[str(s)] as Dictionary)["pub"] = true
		Game.save()

# ---------------- classificação ----------------
## entrada da lista a partir do aviso de um jogador (rank/u ou rank/f): {id, n, p, top, pic, s, lvl}
static func entrada(id: String, d: Dictionary) -> Dictionary:
	var s := int(d.get("s", 0))
	var top := int(d.get("top", 0))
	var p := maxi(0, int(d.get("p", 0)))
	# chegada fora da temporada não vale (relógio do aparelho errado)
	if top > 0 and (top < inicio(s) or top > fim(s) or p < topo()):
		top = 0
	return {"id": id, "n": String(d.get("n", "Jogador")).substr(0, 18), "p": p, "top": top, "pic": int(d.get("pic", 0)),
		"s": s, "lvl": int(d.get("lvl", 1))}

## lista de {id, n, p, top, ...} de UMA temporada em ordem: primeiro as vagas fixas (quem chegou na última patente,
## pela hora de chegada, até 10), depois todo o resto pelos pontos. Cada um ganha "pos" (1, 2, 3...) e "fixo".
static func ordenar(L: Array) -> Array:
	var fix := []
	var resto := []
	var tp := topo()
	for e in L:
		if int(e.get("top", 0)) > 0 and int(e.get("p", 0)) >= tp:
			fix.append(e)
		else:
			resto.append(e)
	fix.sort_custom(func(a, b):
		var ta := int(a.top)
		var tb := int(b.top)
		return ta < tb if ta != tb else String(a.id) < String(b.id))
	if fix.size() > FIXAS:
		resto.append_array(fix.slice(FIXAS))
		fix = fix.slice(0, FIXAS)
	resto.sort_custom(func(a, b):
		var pa := int(a.get("p", 0))
		var pb := int(b.get("p", 0))
		if pa != pb:
			return pa > pb
		return String(a.get("n", "")).to_lower() < String(b.get("n", "")).to_lower() if String(a.get("n", "")) != String(b.get("n", "")) else String(a.id) < String(b.id))
	var out := []
	for e in fix:
		var d: Dictionary = (e as Dictionary).duplicate()
		d["fixo"] = true
		out.append(d)
	for e in resto:
		var d: Dictionary = (e as Dictionary).duplicate()
		d["fixo"] = false
		out.append(d)
	for i in out.size():
		out[i]["pos"] = i + 1
	return out

## quantas vagas fixas ainda estão livres
static func vagas_livres(ordenada: Array) -> int:
	var n := 0
	for e in ordenada:
		if bool(e.get("fixo", false)):
			n += 1
	return maxi(0, FIXAS - n)

## colocação de id na lista ordenada (0 = não está)
static func pos_de(ordenada: Array, id: String) -> int:
	for e in ordenada:
		if String(e.id) == id:
			return int(e.pos)
	return 0

# ---------------- prêmios ----------------
## colocação já premiada na temporada s (0 = ainda não pegou)
static func pegou(s: int) -> int:
	var G = Game.profile.get("rank_got", {})
	return int((G as Dictionary).get(str(s), 0)) if G is Dictionary else 0

## guarda a caixa da colocação no inventário (uma por temporada); devolve o tipo da caixa ("" se não deu)
static func premiar(s: int, pos: int) -> String:
	if pos < 1 or pos > FIXAS or pegou(s) > 0:
		return ""
	var P: Dictionary = Game.profile
	var G = P.get("rank_got", {})
	if not (G is Dictionary):
		G = {}
	(G as Dictionary)[str(s)] = pos
	var ks: Array = (G as Dictionary).keys()
	ks.sort_custom(func(a, b): return int(a) > int(b))
	for k in ks.slice(6):
		(G as Dictionary).erase(k)
	P["rank_got"] = G
	var k := "rk%d" % pos
	load("res://scripts/caixas.gd").add(k)
	Game.save()
	return k
