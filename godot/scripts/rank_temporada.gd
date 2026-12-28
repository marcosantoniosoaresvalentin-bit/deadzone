## RANKING DA TEMPORADA (regras, sem tela; a tela é ranking.gd):
##  - Temporada = a do Passe (battle_pass.gd: 8 semanas, com número e nome). Virou a temporada, os pontos zeram e
##    todo mundo começa de novo em Recruta I.
##  - Pontos: os de cada partida (match_end.gd), somados em Game.profile.rank_pts (só os desta temporada;
##    Game.profile.rank_s = número dela). A partida dá ou TIRA pontos pela colocação (TABELA: quanto mais alta a
##    patente, mais perde quem cai cedo) e dá pontos pelos abates (POR_ABATE). Proteções: Recruta não perde; do
##    Combatente ao Especialista ninguém cai de grupo; do Elite para cima dá para cair (até o Especialista I), mas quem
##    acabou de subir de grupo tem ESCUDO partidas sem cair; quem chegou em Dead Lord V fica nela.
##  - Abandono: a partida ranqueada já desconta o pior resultado na largada (largar) e devolve no fim (fechar). Fechar
##    o jogo, sair pelo botão ou desistir vivo deixa o desconto (abandono_fim). Morreu: o desconto vira o da colocação
##    em que caiu (garantir), e sair depois disso não perde mais nada.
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

# ---------------- pontos de cada partida (Clássico Ranqueado) ----------------
## faixas de colocação pela fração da partida ((colocação - 1) / (total - 1)): 1º lugar, 2º ou top 5%, top 10%, top 20%,
## top 35%, top 50%, top 70% e o resto (quem caiu cedo). Igual no solo, dupla e esquadrão (o total é o de equipes).
const FAIXAS := [0.05, 0.10, 0.20, 0.35, 0.50, 0.70]
## pontos da colocação em cada grupo de patente, na ordem das faixas: quanto mais alta a patente, mais perde quem cai
## cedo e mais longe precisa ir para ganhar (de Lenda para cima, até o top 20% perde um pouco)
const TABELA := [
	[60, 45, 34, 23, 14, 6, 2, 0],              # Recruta: nunca perde
	[60, 45, 32, 21, 11, 3, -5, -9],            # Combatente
	[60, 44, 30, 18, 8, -2, -9, -15],           # Operador
	[62, 44, 29, 15, 3, -6, -14, -21],          # Veterano
	[63, 42, 26, 12, 0, -11, -18, -27],         # Especialista
	[65, 41, 23, 8, -5, -15, -24, -35],         # Elite
	[66, 39, 20, 3, -9, -20, -30, -42],         # Comandante
	[68, 36, 15, -2, -14, -26, -36, -50],       # Lenda
	[69, 33, 11, -6, -18, -30, -42, -57],       # Mito
	[72, 30, 6, -11, -24, -36, -48, -66],       # Dead Lord
]
const POR_ABATE := [8, 7, 6, 6, 5, 5, 4, 4, 3, 3]   # pontos de cada abate, por grupo de patente
const ABATES_MAX := 8                               # abates que contam numa partida
const GRUPO_FIRME := 4        # do Recruta ao Especialista ninguém cai de grupo; acima, cai no máximo até o Especialista I
const ESCUDO := 3             # partidas sem cair de grupo logo depois de subir para um grupo novo (vale do Elite para cima)

## grupo de patente dos pontos p: 0 = Recruta ... 9 = Dead Lord
static func grupo(p: int) -> int:
	return (nivel(p) - 1) / 5

## faixa da colocação (0 = 1º lugar ... 7 = caiu cedo); colocação 0 (sem colocação) = a pior
static func faixa(place: int, total: int) -> int:
	if place <= 0:
		return 7
	if place == 1:
		return 0
	if place == 2:
		return 1
	var f := float(place - 1) / float(maxi(1, total - 1))
	for i in FAIXAS.size():
		if f <= float(FAIXAS[i]) + 0.0001:
			return i + 1
	return 7

## escudo de quem acabou de subir de grupo: {s, g = maior grupo desta temporada, n = partidas que faltam}
static func _escudo() -> Dictionary:
	var e = Game.profile.get("rank_esc")
	if e is Dictionary and int((e as Dictionary).get("s", 0)) == temporada():
		return e
	return {"s": temporada(), "g": 0, "n": 0}

static func escudo_ativo(g: int) -> bool:
	var e := _escudo()
	return int(e.get("n", 0)) > 0 and int(e.get("g", -1)) == g

## depois de cada partida ranqueada: gasta uma do escudo e, subiu para um grupo novo (o maior da temporada), ganha outro
static func _escudo_depois(g0: int, g1: int) -> void:
	var e: Dictionary = _escudo().duplicate()
	if int(e.get("n", 0)) > 0 and int(e.get("g", -1)) == g0:
		e["n"] = int(e.n) - 1
	if g1 > int(e.get("g", 0)):
		e = {"s": temporada(), "g": g1, "n": ESCUDO}
	Game.profile["rank_esc"] = e

## até onde dá para cair a partir de p0: Recruta não perde; até o Especialista não sai do grupo; acima disso não passa
## do começo do Especialista; com o escudo não sai do grupo; na última patente fica nela
static func piso(p0: int) -> int:
	var tp := topo()
	if p0 >= tp:
		return tp
	var g := grupo(p0)
	if g == 0:
		return p0
	var f := pts_de(mini(g, GRUPO_FIRME) * 5 + 1)
	if escudo_ativo(g):
		f = maxi(f, pts_de(g * 5 + 1))
	return mini(f, p0)

## detalhe dos pontos de uma partida a partir de p0 (pontos de antes): {d = total com as proteções, pc = colocação,
## pk = abates, pp = proteção (o que o piso devolveu), fx = faixa, g = grupo de antes}
static func calcular(p0: int, place: int, total: int, kills: int) -> Dictionary:
	var g := grupo(p0)
	var fx := faixa(place, total)
	var pc := int(TABELA[g][fx])
	var pk := int(POR_ABATE[g]) * clampi(kills, 0, ABATES_MAX)
	var d := pc + pk
	var pp := 0
	if d < 0:
		var lim := piso(p0) - p0
		if d < lim:
			pp = lim - d
			d = lim
	return {"d": d, "pc": pc, "pk": pk, "pp": pp, "fx": fx, "g": g}

## só o total (com as proteções)
static func resultado(p0: int, place: int, total: int, kills: int) -> int:
	return int(calcular(p0, place, total, kills).d)

## o pior resultado possível agora (último lugar, sem abate): o que a partida desconta na largada e o que sair custa
static func pior(p0: int, total: int) -> int:
	return resultado(p0, maxi(3, total), maxi(3, total), 0)

# ---------------- partida ranqueada em andamento (contra quem sai no meio) ----------------
## Game.profile.rank_pend = {id, p0, d, s, t, tot, team, map, pl, k}: p0 = pontos antes da partida; d = o que já foi
## descontado (o pior, ou o da colocação em que morreu); pl/k = colocação/abates garantidos (0 = ainda vivo)
static func pend() -> Dictionary:
	var d = Game.profile.get("rank_pend")
	return d if d is Dictionary else {}

## partida ranqueada nova começou (main.gd): já desconta o pior resultado. A mesma partida de novo (CONTINUAR) não
## desconta outra vez; outra que tinha ficado para trás vira abandono. Devolve o desconto (0 ou negativo).
static func largar(id: String, total: int, team := "", mapa := "") -> int:
	checar()
	abandono_fim(id)
	var pd := pend()
	if not pd.is_empty():
		return int(pd.get("d", 0))                # é esta mesma (voltou para ela)
	var P: Dictionary = Game.profile
	var p0 := int(P.get("rank_pts", 0))
	var d := pior(p0, total)
	P["rank_pend"] = {"id": id, "p0": p0, "d": d, "s": temporada(), "t": int(Time.get_unix_time_from_system()),
		"tot": total, "team": team, "map": mapa, "pl": 0, "k": 0}
	P["rank_pts"] = p0 + d
	Game.save()
	return d

## morreu (main.gd): a colocação em que caiu fica garantida; fechar o jogo ou sair depois disso não perde mais que ela
static func garantir(id: String, place: int, total: int, kills: int) -> void:
	var pd := pend()
	if pd.is_empty() or String(pd.get("id", "")) != id or int(pd.get("s", 0)) != temporada():
		return
	var p0 := int(pd.get("p0", 0))
	var d := resultado(p0, place, total, kills)
	pd["d"] = d
	pd["pl"] = place
	pd["k"] = kills
	Game.profile["rank_pts"] = p0 + d
	Game.save()

## voltou a viver (renasceu pela equipe): o desconto volta a ser o pior e sair conta como abandono de novo
static func reabrir(id: String) -> void:
	var pd := pend()
	if pd.is_empty() or String(pd.get("id", "")) != id or int(pd.get("s", 0)) != temporada():
		return
	var p0 := int(pd.get("p0", 0))
	var d := pior(p0, int(pd.get("tot", 0)))
	pd["d"] = d
	pd["pl"] = 0
	pd["k"] = 0
	Game.profile["rank_pts"] = p0 + d
	Game.save()

## quanto sair agora custa (o desconto que fica): 0 sem partida ranqueada em andamento
static func custo_saida(id: String) -> int:
	var pd := pend()
	if pd.is_empty() or String(pd.get("id", "")) != id:
		return 0
	return int(pd.get("d", 0))

## fim da partida ranqueada (match_end.gd): devolve o desconto da largada e entra o resultado de verdade.
## id = o da largada ("" = partida sem desconto: entra direto). {d, pc, pk, pp, fx, g, p0, p, ja}
## ja = true: esta partida já tinha virado abandono (outra começou antes): não muda mais nada
static func fechar(id: String, place: int, total: int, kills: int) -> Dictionary:
	checar()
	var P: Dictionary = Game.profile
	var p0 := int(P.get("rank_pts", 0))
	if id != "":
		var pd := pend()
		if pd.is_empty() or String(pd.get("id", "")) != id:
			return {"d": 0, "pc": 0, "pk": 0, "pp": 0, "fx": faixa(place, total), "g": grupo(p0), "p0": p0, "p": p0, "ja": true}
		P.erase("rank_pend")
		if int(pd.get("s", 0)) == temporada():
			p0 = int(pd.get("p0", p0))
		else:
			_devolver(pd)                         # a temporada virou no meio da partida: o desconto volta para a que acabou
	var r := calcular(p0, place, total, kills)
	var p1 := maxi(0, p0 + int(r.d))
	P["rank_pts"] = p1
	_escudo_depois(grupo(p0), grupo(p1))
	r["p0"] = p0
	r["p"] = p1
	r["ja"] = false
	return r

## a partida ranqueada que ficou para trás não volta mais (começou outra, saiu pelo botão, desistiu vivo, voltou e ela
## já tinha acabado): o desconto fica. keep = id da partida que segue (essa não fecha); id_so = só fecha se for essa;
## com_hist = põe no histórico (match_end.gd põe a dele). Devolve a partida que fechou ({} = nenhuma).
static func abandono_fim(keep := "", id_so := "", com_hist := true) -> Dictionary:
	var pd := pend()
	if pd.is_empty():
		return {}
	var id := String(pd.get("id", ""))
	if (keep != "" and id == keep) or (id_so != "" and id != id_so):
		return {}
	var P: Dictionary = Game.profile
	P.erase("rank_pend")
	if int(pd.get("s", 0)) == temporada():
		var p0 := int(pd.get("p0", 0))
		_escudo_depois(grupo(p0), grupo(p0 + int(pd.get("d", 0))))
	if com_hist:
		var H: Array = P.get("history", []) if P.get("history", []) is Array else []
		H.push_front({"t": int(pd.get("t", Time.get_unix_time_from_system())), "tab": "br", "team": String(pd.get("team", "solo")),
			"map": String(pd.get("map", "")), "place": int(pd.get("pl", 0)), "total": int(pd.get("tot", 0)),
			"kills": int(pd.get("k", 0)), "dmg": 0, "time": 0, "win": false, "rp": int(pd.get("d", 0)), "rk": true,
			"ab": int(pd.get("pl", 0)) <= 0, "rid": id})
		P["history"] = H.slice(0, 20)
	Game.save()
	return pd

## a temporada virou no meio da partida: o resultado guardado da que acabou volta para os pontos de antes da largada
static func _devolver(pd: Dictionary) -> void:
	var H := hist()
	var k := str(int(pd.get("s", 0)))
	if H.get(k) is Dictionary:
		var h: Dictionary = H[k]
		h["p"] = maxi(0, int(h.get("p", 0)) - int(pd.get("d", 0)))
		h["pub"] = false                          # publica de novo com o número certo
