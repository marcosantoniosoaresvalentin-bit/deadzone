## Inclinar o corpo para o lado (os dois botões de inclinação: espiar e atirar da quina de uma casa ou de um muro).
## Os números e as contas daqui valem igual no jogador (player.gd), na arma e na saída da bala (gun.gd), no boneco
## dos outros jogadores (remote_arms.gd, match_net.gd) e no acerto de tiro de todos os aparelhos (br_net, contra_net,
## net.gd ray_hit). "ln" é quanto inclinou: -1 = esquerda inteira, 0 = reto, 1 = direita inteira. O tronco gira em
## volta da cintura no eixo da frente do corpo; as pernas ficam no lugar. Só em pé ou agachado (st 0 e 1).
extends RefCounted

## o tronco todo com a inclinação inteira (rad, uns 20 graus): hold.gd espalha pelos ossos da coluna (LEAN_BONES), da
## barriga para cima; a cintura e as pernas ficam paradas
const ANG := 0.36
## a mesma inclinação como um giro só (rad), em pé e agachado: é o que a cabeça, o pescoço e o peito fazem na pose de
## verdade (medido nos ossos do boneco com hold.gd: em pé a cabeça sai 0,15 m para o lado e desce 0,02 m), usado no
## acerto, na câmera e na saída da bala
const RIG := [0.30, 0.30]
## altura (m acima dos pés) do centro desse giro, em pé e agachado: a coluna dobra aos poucos da barriga para cima,
## então o giro equivalente fica um pouco acima da cintura
const PIVO := [1.08, 0.74]
## no boneco dos outros jogadores: quanto a inclinação recebida pela rede anda por segundo para chegar na de quem
## mandou (ela já vem macia de lá)
const VEL := 8.0
## o tempo de assentar a inclinação de quem aperta o botão (s): sai e volta macio, começa devagar, acelera e para
## devagar, sem balanço (perto de 0,25 s até a inteira)
const SUAVE := 0.1

## anda "cur" até "alvo" como uma mola sem balanço. Devolve x = o valor novo, y = a velocidade nova (guardar para o
## próximo quadro)
static func suave(cur: float, alvo: float, vel: float, dt: float) -> Vector2:
	if dt <= 0.0:
		return Vector2(cur, vel)
	var w := 2.0 / SUAVE
	var x := w * dt
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var dif := cur - alvo
	var tmp := (vel + w * dif) * dt
	var nv := (vel - w * tmp) * e
	var out := alvo + (dif + tmp) * e
	if (alvo - cur > 0.0) == (out > alvo):       # passaria do alvo: para nele
		return Vector2(alvo, 0.0)
	return Vector2(out, nv)

## frente e lado direito do corpo com o giro do modelo "rot" (model.rotation.y; o modelo olha para +Z)
static func frente(rot: float) -> Vector3:
	return Vector3(sin(rot), 0.0, cos(rot))

static func lado(rot: float) -> Vector3:
	return Vector3(-cos(rot), 0.0, sin(rot))

## postura pelo topo da cápsula de acerto (br_net.ray_hit: 1,58 em pé, 1,15 agachado, 0,45 deitado, 0,75 caído)
static func st_topo(top: float) -> int:
	return 0 if top > 1.3 else (1 if top > 1.0 else 2)

## quanto um ponto do corpo na altura h (m acima dos pés) sai do lugar com a inclinação ln (mundo). Abaixo da cintura,
## deitado ou caído: nada
static func desvio(ln: float, rot: float, h: float, st: int) -> Vector3:
	if absf(ln) < 0.001 or st < 0 or st > 1:
		return Vector3.ZERO
	var r := maxf(0.0, h - float(PIVO[st]))
	var a := float(RIG[st]) * clampf(ln, -1.0, 1.0)
	return lado(rot) * (r * sin(a)) + Vector3(0.0, -r * (1.0 - cos(a)), 0.0)

## o eixo do corpo inclinado na altura y (m acima dos pés): quanto ele saiu para o lado (mundo, horizontal)
static func eixo(ln: float, rot: float, y: float, st: int) -> Vector3:
	if absf(ln) < 0.001 or st < 0 or st > 1:
		return Vector3.ZERO
	return lado(rot) * (maxf(0.0, y - float(PIVO[st])) * tan(float(RIG[st]) * clampf(ln, -1.0, 1.0)))

## o topo da cápsula (m acima dos pés) com a inclinação: o tronco tomba e a cabeça desce um pouco
static func topo(ln: float, top: float, st: int) -> float:
	if absf(ln) < 0.001 or st < 0 or st > 1 or top <= float(PIVO[st]):
		return top
	return float(PIVO[st]) + (top - float(PIVO[st])) * cos(float(RIG[st]) * clampf(ln, -1.0, 1.0))

## tiro na cápsula de quem pode estar inclinado: a mesma cápsula de sempre (de base + lo até base + top, raio 0,3), com
## o pedaço de cima da cintura girado em volta dela. head_ok: a ponta de cima vale cabeça (em pé e não caído).
## Devolve {"t": distância no raio, "head": cabeça} ou vazio (errou)
static func ray(o: Vector3, d: Vector3, base: Vector3, lo: float, top: float, ln: float, rot: float, head_ok: bool) -> Dictionary:
	var st := st_topo(top)
	if absf(ln) < 0.001 or st > 1 or top <= float(PIVO[st]) + 0.05:
		var t0: float = DZBots._ray_capsule(o, d, base + Vector3(0, lo, 0), base + Vector3(0, top, 0), 0.3)
		if t0 < 0.0:
			return {}
		return {"t": t0, "head": head_ok and (o + d * t0).y > base.y + top - 0.11}
	var P := base + Vector3(0.0, float(PIVO[st]), 0.0)
	var t1: float = DZBots._ray_capsule(o, d, base + Vector3(0, lo, 0), P, 0.3)
	# o tronco: o raio vai para o corpo reto (girado de volta em volta da cintura) e a conta é a de sempre
	var Ri := Basis(frente(rot), -float(RIG[st]) * clampf(ln, -1.0, 1.0))
	var o2 := P + Ri * (o - P)
	var d2 := Ri * d
	var t2: float = DZBots._ray_capsule(o2, d2, P, base + Vector3(0, top, 0), 0.3)
	if t2 >= 0.0 and (t1 < 0.0 or t2 <= t1):
		return {"t": t2, "head": head_ok and (o2 + d2 * t2).y > base.y + top - 0.11}
	if t1 >= 0.0:
		return {"t": t1, "head": false}
	return {}
