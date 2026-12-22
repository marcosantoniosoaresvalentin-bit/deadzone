## Voz FALSA para os testes da SALA DE ESPERA (tools/sala_espera_teste.gd): a mesma API do voz.gd, sem áudio.
## "falantes" (pid -> nível) faz o sinal falando sair ~10 vezes por segundo, como quando alguém fala de verdade.
extends Node

signal falando(pid: String, nivel: float)
signal mic_negado

static var mudos := {}

var mic := false
var som := true
var na_partida := false
var mic_alvo := "equipe"
var som_de := "equipe"
var tem_mic := true                # pode_mic(): false = aplicativo antigo, sem microfone
var negar := false                 # ligar_mic(true): o Android recusa a permissão
var falantes := {}                 # pid -> nível (0..1)
var feito: Array = []
var _t := 0.0

func ligar(prefixo: String, eu: String, lado_de: Callable) -> void:
	feito.append(["ligar", prefixo, eu, lado_de.is_valid()])

func pode_mic() -> bool:
	return tem_mic

func ligar_mic(v: bool) -> void:
	feito.append(["ligar_mic", v])
	if v and negar:
		mic = false
		mic_negado.emit()
		return
	mic = v and tem_mic

func mutar(pid: String, v: bool) -> void:
	feito.append(["mutar", pid, v])
	if v:
		mudos[pid] = true
	else:
		mudos.erase(pid)

func desligar() -> void:
	feito.append(["desligar"])
	mic = false
	falantes.clear()

func injetar_pcm(_frames: PackedVector2Array, _rate: int) -> void:
	pass

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.1
	for pid in falantes:
		falando.emit(String(pid), clampf(float(falantes[pid]) * randf_range(0.55, 1.0), 0.0, 1.0))
