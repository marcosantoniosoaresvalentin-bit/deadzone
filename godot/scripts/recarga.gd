## RECARGA (tela cheia, separada da loja de itens): comprar Moedas DZ e dinheiro para a conta do jogador.
## A conta é identificada pelo ID do jogo (DZ-XXXXXX), mostrado no cartão da esquerda junto com o nome.
## Usa o mesmo visual e os mesmos pacotes da loja (shop.gd): só o menu da esquerda muda.
## Por enquanto nada é vendido de verdade: tocar em comprar mostra "EM BREVE".
extends "res://scripts/shop.gd"

var start := "dz"

func _ready() -> void:
	super._ready()
	layer = 27          # por cima da loja de itens

func is_recarga() -> bool:
	return true

func first_tab() -> String:
	return start if start == "din" else "dz"

## + do saldo aqui dentro: só troca a aba
func _plus(tb: String) -> void:
	show_tab(tb)

func _menu() -> void:
	DZUI.label(root, "RECARGA", Vector2(300, 30), 44, YEL, true)
	# cartão da conta: nome e ID do jogo (é para essa conta que vai a recarga)
	var acc := _btn(root, Vector2(18, 112), Vector2(262, 118), Color(0.04, 0.04, 0.06, 0.88), Color(1, 0.79, 0.2, 0.55))
	DZUI.icon(acc, "id", Vector2(14, 14), 30, YEL)
	DZUI.label(acc, "CONTA", Vector2(54, 14), 22, Color(1, 1, 1, 0.6), true)
	var nm := DZUI.label(acc, String(Game.profile.get("name", "")), Vector2(14, 48), 24, Color.WHITE, true)
	nm.size = Vector2(234, 30)
	nm.clip_text = true
	DZUI.label(acc, "ID " + String(Game.profile.get("id", "")), Vector2(14, 80), 22, YEL, true)
	var y := 250.0
	for e in [["dz", "MOEDAS DZ", "res://assets/ui/moeda_dz_loja.png"], ["din", "DINHEIRO", "res://assets/ui/dinheiro.png"]]:
		var k: String = e[0]
		var b := _btn(root, Vector2(18, y), Vector2(262, 60), Color(0.05, 0.05, 0.07, 0.7), Color(1, 1, 1, 0.08))
		var t := TextureRect.new()
		t.texture = load(e[2])
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.position = Vector2(10, 6)
		t.size = Vector2(48, 48)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(t)
		var lb := DZUI.label(b, e[1], Vector2(70, 13), 24, Color.WHITE, true)
		lb.size = Vector2(190, 34)
		DZUI.hit(b, func(): show_tab(k))
		_tab_btns[k] = b
		y += 70.0
