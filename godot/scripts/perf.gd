## Tempo gasto por sistema do jogo (só mede enquanto o painel de desempenho está aberto: toque no marcador de FPS).
## Cada sistema soma os microssegundos do seu quadro aqui; o painel mostra os que mais pesam.
extends RefCounted

static var on := false
static var acc := {}

static func add(k: String, t0: int) -> void:
	if on:
		acc[k] = int(acc.get(k, 0)) + Time.get_ticks_usec() - t0
