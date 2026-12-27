## TEMPO DAS SKINS TEMPORÁRIAS (passe de batalha), para todas: arma (gun_skin.gd) e veículo (veh_skin.gd).
##  - now(): hora que nunca volta (guarda a maior já vista em Game.profile.clk), então atrasar o relógio do
##    celular não estica a skin.
##  - fmt(): o tempo que falta com dias, horas e minutos ("6D 05H 09MIN"); no último dia, horas, minutos e
##    segundos ("05H 09MIN 30S").
##  - live(): prende num rótulo um relógio que atualiza o texto a cada segundo (some junto com o rótulo).
extends RefCounted

static func now() -> int:
	var t := maxi(int(Time.get_unix_time_from_system()), _firme())
	var c := int(Game.profile.get("clk", 0))
	if t > c:
		Game.profile["clk"] = t
		return t
	return c

## hora firme da nuvem (conta.gd agora_firme: a da última resposta + o tempo do relógio interno do jogo), para
## adiantar e depois voltar o relógio do celular também não congelar o tempo das skins; 0 = a nuvem não respondeu
static var _conta: Node = null
static func _firme() -> int:
	if _conta == null or not is_instance_valid(_conta):
		_conta = null
		var ml := Engine.get_main_loop()
		if ml is SceneTree and (ml as SceneTree).root:
			_conta = (ml as SceneTree).root.get_node_or_null("Conta")
		if _conta == null:
			return 0
	var f := int(_conta.call("agora_firme")) if _conta.has_method("agora_firme") else 0
	return f if f > 1600000000 else 0

static func fmt(s: int) -> String:
	s = maxi(0, s)
	if s >= 86400:
		return Game.t("%dD %02dH %02dMIN") % [s / 86400, (s % 86400) / 3600, (s % 3600) / 60]
	return Game.t("%02dH %02dMIN %02dS") % [s / 3600, (s % 3600) / 60, s % 60]

## liga o rótulo ao tempo que falta e conta ao vivo.
##  left: Callable -> segundos que faltam; txt: Callable(tempo: String) -> texto do rótulo (sem ele, só o tempo);
##  done: chamado uma vez quando o tempo acaba (para a tela tirar a skin que venceu);
##  fit: fundo do rótulo que acompanha a largura do texto (fica preso pela direita), com pad de folga.
static func live(lb: Label, left: Callable, txt := Callable(), done := Callable(), fit: Control = null, pad := 0.0) -> void:
	var tm := Timer.new()
	tm.wait_time = 1.0
	tm.autostart = true          # começa quando o rótulo entra na tela
	lb.add_child(tm)
	var put := func(s: int) -> void:
		var t := fmt(s)
		lb.text = String(txt.call(t)) if txt.is_valid() else t
		if fit != null:
			var r := fit.position.x + fit.size.x
			fit.size.x = lb.get_minimum_size().x + pad
			fit.position.x = r - fit.size.x
	put.call(int(left.call()))
	tm.timeout.connect(func() -> void:
		var s := int(left.call())
		put.call(s)
		if s <= 0:
			tm.stop()
			if done.is_valid():
				done.call_deferred())
