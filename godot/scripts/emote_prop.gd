## Objeto do emote na mão (a ficha do "O Último Acordo"): fica em todo personagem e aparece sozinho quando a
## animação do emote toca — no lobby, na partida e nos outros jogadores online — seguindo os ossos da mão
## quadro a quadro (entre os dedos, nos nós dos dedos, no ar, fechada no punho, de volta ao bolso).
## Para outro emote com objeto: pôr uma função em PROPS e o nome do clipe em scripts/emotes.gd.
extends Node3D

var ap: AnimationPlayer
var sk: Skeleton3D
var coin: MeshInstance3D
var _toss0 := Vector3.ZERO
var _ids := {}
const R := 0.0175                    # raio da ficha (m)

func _ready() -> void:
	process_priority = 100           # depois da animação: a ficha anda junto com a mão do mesmo quadro
	top_level = true
	var root := get_parent()
	ap = root.get_node_or_null("DZAnim")
	sk = DZAnim.find_skeleton(root)
	coin = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.2
	cm.radial_segments = 28
	cm.rings = 1
	coin.mesh = cm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/emotes/ficha.gdshader")
	coin.material_override = mat
	coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(coin)
	coin.visible = false

func _b(n: String) -> Vector3:
	if not _ids.has(n):
		_ids[n] = sk.find_bone(n)
	var i: int = _ids[n]
	return sk.global_transform * sk.get_bone_global_pose(i).origin if i >= 0 else sk.global_position

func _process_dz(_dt: float) -> void:
	if ap == null or sk == null:
		return
	if ap.current_animation != "Emote_UltimoAcordo" or not get_parent().visible:
		coin.visible = false
		return
	_acordo(ap.current_animation_position)

## mão direita: origem, frente (punho -> dedos), através (indicador -> mínimo) e "costas" da mão
func _hand() -> Dictionary:
	var H := _b("RightHand")
	var M := _b("RightHandMiddle1")
	var fwd := (M - H).normalized()
	var across := (_b("RightHandPinky1") - _b("RightHandIndex1")).normalized()
	var back := fwd.cross(across).normalized()
	return {"H": H, "M": M, "fwd": fwd, "across": across, "back": back}

## ficha de pé: faces viradas para "n", escala certa
func _put(p: Vector3, n: Vector3, spin := 0.0, ax := Vector3.ZERO) -> void:
	var up := n.normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	var fw := side.cross(up).normalized()
	var B := Basis(side, up, fw)
	if spin != 0.0 and ax != Vector3.ZERO:
		B = Basis(ax.normalized(), spin) * B
	coin.global_transform = Transform3D(B * Basis.from_scale(Vector3(R, R, R)), p)     # malha: raio 1, espessura 0,2
	coin.visible = true

func _pinch(h: Dictionary) -> Vector3:
	# entre a ponta do polegar e a lateral do indicador
	return (_b("RightHandThumb3") + _b("RightHandIndex2")) * 0.5 + h.back * 0.004

func _acordo(t: float) -> void:
	var h := _hand()
	if t < 1.2 or t > 5.12:
		coin.visible = false                       # ainda no bolso / já guardada
		return
	if t < 1.8:
		_put(_pinch(h), h.across)                  # saindo do bolso, presa entre polegar e indicador
	elif t < 3.0:
		# anda pelos nós dos dedos: indicador -> mínimo -> volta, virando a cada dedo
		var path := ["RightHandIndex2", "RightHandMiddle2", "RightHandRing2", "RightHandPinky2", "RightHandRing2", "RightHandMiddle2"]
		var u: float = (t - 1.8) / 1.2 * float(path.size())
		var i := int(floor(u)) % path.size()
		var f: float = u - floor(u)
		var bk: Vector3 = h.back
		var a: Vector3 = _b(path[i]) + bk * (R * 0.75)
		var b: Vector3 = _b(path[(i + 1) % path.size()]) + bk * (R * 0.75)
		var p: Vector3 = a.lerp(b, f) + bk * (sin(f * PI) * R * 0.5)
		_put(p, h.back, f * PI, h.fwd)
	elif t < 3.55:
		_put(_pinch(h) + h.back * 0.002, h.back.lerp(h.across, 0.5))        # no polegar, pronta para o peteleco
		_toss0 = coin.global_position
	elif t < 4.65:
		# no ar: sobe ~40 cm girando e cai exatamente onde a mão está agora
		var s := (t - 3.55) / 1.1
		var tgt := _pinch(h)
		var p: Vector3 = _toss0.lerp(tgt, s) + Vector3.UP * (0.42 * 4.0 * s * (1.0 - s))
		_put(p, Vector3.UP, s * TAU * 5.0, h.across)
	else:
		# fechada no punho (aparece só a beirada entre os dedos) até guardar
		var hh: Vector3 = h.H
		var hm: Vector3 = h.M
		var hb: Vector3 = h.back
		var p: Vector3 = hh.lerp(hm, 0.55) - hb * 0.012
		_put(p, h.across)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_dz(dt)
	preload("res://scripts/perf.gd").add("bonecos", t0)
