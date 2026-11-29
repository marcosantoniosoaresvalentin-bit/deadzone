## Física do tecido da camiseta: uma mola amortecida por personagem. A barra e as mangas ficam para trás quando o corpo acelera,
## o vento da corrida/queda empurra o pano para trás e faz ondular, e o giro do corpo joga a barra para o lado.
## O resultado (em cm, no espaço do modelo) vai para o shader, que aplica mais embaixo e menos no peito.
extends Node

var root: Node3D
var mi: MeshInstance3D
var mat: ShaderMaterial
var x := Vector3.ZERO        # deslocamento atual do pano (m, mundo)
var xv := Vector3.ZERO
var _lp := Vector3.ZERO
var _lv := Vector3.ZERO
var _lyaw := 0.0
var _flut := 0.0
var _t := 0.0
var _first := true
const K := 85.0              # rigidez da mola
const C := 6.5               # amortecimento (baixo: o pano balança e volta)

func _process(dt: float) -> void:
	if root == null or not is_instance_valid(mi) or dt <= 0.0:
		return
	dt = minf(dt, 0.05)
	_t += dt
	var p: Vector3 = root.global_position
	var bz: Vector3 = root.global_basis.z
	var yaw := atan2(bz.x, bz.z)
	if _first:
		_first = false
		_lp = p
		_lyaw = yaw
	var v: Vector3 = (p - _lp) / dt
	if v.length() > 80.0:            # teleporte: não deixa o pano voar
		v = Vector3.ZERO
		x = Vector3.ZERO
		xv = Vector3.ZERO
	var acc: Vector3 = ((v - _lv) / dt).limit_length(60.0)
	var w := wrapf(yaw - _lyaw, -PI, PI) / dt
	_lp = p
	_lv = v
	_lyaw = yaw
	var right: Vector3 = root.global_basis.x.normalized()
	var speed := v.length()
	# alvo: inércia (fica para trás na aceleração), arrasto do ar (vento contra o movimento), giro (barra vai para fora)
	var tgt: Vector3 = -acc * 0.0016 - v.limit_length(10.0) * 0.0042
	tgt += right * clampf(w, -8.0, 8.0) * 0.004
	tgt.y = minf(tgt.y, 0.01)
	tgt = tgt.limit_length(0.07)
	var a: Vector3 = (tgt - x) * K - xv * C
	xv += a * dt
	x += xv * dt
	x = x.limit_length(0.09)
	_flut = lerpf(_flut, clampf(speed / 7.0, 0.0, 1.6), minf(1.0, dt * 3.0))
	# respiração parada: pano mexe de leve
	var idle := Vector3(0, 0, 0.0025 * sin(_t * 1.6))
	var loc: Vector3 = mi.global_basis.inverse() * (x + root.global_basis * idle)
	mat.set_shader_parameter("sway", loc)
	mat.set_shader_parameter("flutter", _flut)
