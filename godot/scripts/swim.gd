## NATAÇÃO (filho do jogador, "Nado"): o mar fica no y = 0 (map.gd) e o fundo desce até uns 14 m.
##  - entra nadando quando a água passa de ENTER m nos pés; sai andando quando encosta no fundo raso.
##  - na superfície: boia com a cabeça para fora (parado: batendo as pernas; andando: crawl de barriga);
##    o analógico nada para onde a câmera olha; o botão de correr (ou a corrida travada do analógico) nada
##    mais rápido.
##  - botões SUBIR e DESCER (segurar): DESCER mergulha de cabeça; SUBIR volta para a superfície. Embaixo
##    d'água o corpo sobe devagar sozinho; nadando embaixo d'água é nado de peito.
##  - FÔLEGO: embaixo d'água gasta (BREATH_S s de ar); acabou, perde vida (DROWN_DPS por segundo) até subir;
##    na superfície enche de novo.
##  - na água a arma vai para as costas (não atira nem cura); a câmera embaixo d'água fica azulada; em volta
##    do corpo, na superfície, a água faz ondinhas (mais fortes nadando).
##  - parede invisível: ninguém nada para fora do círculo do gás do começo da partida (WALL_R).
extends Node

const DZSteps = preload("res://scripts/steps.gd")
const WATER_Y := 0.0
const ENTER := 1.3          # água mais funda que isso nos pés: nada
const LEAVE := 1.15         # encostou no fundo com menos água que isso: anda
const SURF_IDLE := -1.42    # altura dos pés boiando parado (de pé na água, cabeça para fora)
const SURF_MOVE := -0.92    # nadando na superfície (deitado, costas na linha d'água)
const SPEED := 2.4
const FAST := 4.0
const UNDER_SPEED := 2.0
const DOWN_V := 2.3
const UP_V := 2.8
const RISE_V := 0.45        # embaixo d'água sem apertar nada: sobe devagar
const BREATH_S := 18.0
const REFILL_S := 3.5
const DROWN_DPS := 9.0
const HEAD := 1.6           # altura da boca a partir dos pés (em pé)
const WALL_R := 1785.0      # gás do começo da partida (zone.gd R0 = 1790)

var p                       # player.gd
var active := false
var breath := 1.0
var up_held := false
var down_held := false
var under := false          # cabeça embaixo d'água
var _slot := -1
var _stroke := 0.0
var _up_t := 0.0
var wake: MeshInstance3D
var _tint: CanvasLayer
var _tint_r: ColorRect

func _ready() -> void:
	wake = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4.5, 4.5)
	wake.mesh = pm
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WAKE_SHADER
	sm.shader = sh
	wake.material_override = sm
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.top_level = true
	wake.visible = false
	add_child(wake)
	_tint = CanvasLayer.new()
	_tint.layer = -1
	_tint_r = ColorRect.new()
	_tint_r.color = Color(0.03, 0.22, 0.32, 0.5)
	_tint_r.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.add_child(_tint_r)
	_tint.visible = false
	add_child(_tint)

const WAKE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float amt = 0.0;
uniform vec2 dir = vec2(0.0, 1.0);
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	// ondinhas saindo do corpo + espuma em volta
	float rings = 0.5 + 0.5 * sin(r * 22.0 - TIME * (5.0 + 5.0 * amt));
	rings = smoothstep(0.55, 0.95, rings);
	float fade = smoothstep(1.0, 0.25, r);
	float foam = smoothstep(0.42, 0.12, r) * (0.35 + 0.4 * amt);
	// rastro em V para trás quando nada
	float back = -dot(q, dir);
	float side = abs(dot(q, vec2(dir.y, -dir.x)));
	float v = smoothstep(0.08, 0.0, abs(side - back * 0.55)) * step(0.0, back) * amt;
	float a = (rings * fade * (0.18 + 0.32 * amt) + foam + v * 0.6 * fade) ;
	ALBEDO = vec3(0.92, 0.97, 1.0);
	ALPHA = clamp(a, 0.0, 0.85);
}
"""

func enabled() -> bool:
	return not DZSteps.arena

## chamado pelo jogador no chão: true = está nadando (o jogador não faz o movimento de andar)
func check() -> bool:
	if not enabled() or p.veh != null:
		return false
	var y: float = p.global_position.y
	if not active:
		if y < WATER_Y - ENTER:
			_enter()
	elif p.is_on_floor() and y > WATER_Y - LEAVE and not down_held:
		_leave()
	elif y > WATER_Y + 1.5:
		_leave()                    # bem acima da água (o jogo pôs no chão): não puxa de volta para a "superfície"
	return active

func _enter() -> void:
	active = true
	p.cancel_use()
	if p.stance != DZPlayer.Stance.STAND:
		p.set_stance(DZPlayer.Stance.STAND)
	_slot = p._holster()
	var vy: float = p.velocity.y
	p.velocity.y = vy * 0.15
	if vy < -4.0:
		p._sound("land", -6.0)
	p._footstep(-2.0, 0.8)
	p._force_anim("SwimIdle", 0.25)

func _leave() -> void:
	active = false
	under = false
	up_held = false
	down_held = false
	wake.visible = false
	_tint.visible = false
	p._unholster(_slot)
	_slot = -1

## saiu da água de outro jeito (morreu, entrou em veículo...)
func reset() -> void:
	if active:
		_leave()

func jump() -> void:
	_up_t = 0.45                    # pular na água = um impulso para cima

func process(dt: float) -> void:
	var dir: Vector3 = p.intent_dir()
	if dir.length() > 1.0:
		dir = dir.normalized()
	var amount := minf(dir.length(), 1.0)
	var y: float = p.global_position.y
	var surf := lerpf(SURF_IDLE, SURF_MOVE, smoothstep(0.1, 0.6, amount))
	var go_up := up_held or _up_t > 0.0
	_up_t = maxf(0.0, _up_t - dt)
	under = y + HEAD < WATER_Y - 0.12
	var sp := (FAST if p.sprint else SPEED) if not under else (UNDER_SPEED * (1.5 if p.sprint else 1.0))
	var vy := 0.0
	if down_held:
		vy = -DOWN_V
	elif go_up and y < surf - 0.05:
		vy = UP_V
	elif y < surf - 0.3:
		vy = RISE_V
	else:
		vy = clampf((surf - y) * 3.0, -1.5, 1.5)
	var k := minf(1.0, dt * 4.0)
	p.velocity.x = lerpf(p.velocity.x, dir.x * sp, k)
	p.velocity.z = lerpf(p.velocity.z, dir.z * sp, k)
	p.velocity.y = lerpf(p.velocity.y, vy, minf(1.0, dt * 5.0))
	p.move_and_slide()
	# não passa da superfície nadando, nem do gás do começo
	var gp: Vector3 = p.global_position
	if gp.y > surf + 0.02 and not down_held:
		gp.y = lerpf(gp.y, surf, minf(1.0, dt * 6.0))
	var c: Vector2 = p.ISLAND_C
	var d := Vector2(gp.x - c.x, gp.z - c.y)
	if d.length() > WALL_R:
		if d.length() > WALL_R + 1.0:
			p.tp_n += 1             # caiu na água bem depois do gás (saiu do helicóptero no mar): o puxão até a parede
			                        # é do jogo, não teleporte (vai na rede; a vigia dos outros não conta)
		d = d.normalized() * WALL_R
		gp.x = c.x + d.x
		gp.z = c.y + d.y
		p.velocity.x = 0.0
		p.velocity.z = 0.0
	p.global_position = gp
	# corpo virado para onde nada (parado: para onde a câmera olha, devagar)
	var hv := Vector2(p.velocity.x, p.velocity.z)
	var face: float = atan2(hv.x, hv.y) if hv.length() > 0.4 else p.yaw + PI
	p.model.rotation.y = lerp_angle(p.model.rotation.y, face, minf(1.0, dt * (6.0 if hv.length() > 0.4 else 1.5)))
	_anim(hv.length(), sp)
	_breath(dt)
	# braçadas: som de água
	_stroke += hv.length() * dt
	if _stroke > (1.6 if not under else 2.2):
		_stroke = 0.0
		p._footstep(-8.0 if not under else -16.0, 0.75 if not under else 0.55)
	# ondinhas e câmera embaixo d'água
	var at_top: bool = gp.y + HEAD > WATER_Y - 0.5
	wake.visible = at_top
	if at_top:
		wake.global_position = Vector3(gp.x, WATER_Y + 0.04, gp.z)
		wake.global_rotation = Vector3.ZERO
		var sm := wake.material_override as ShaderMaterial
		sm.set_shader_parameter("amt", clampf(hv.length() / FAST, 0.0, 1.0))
		if hv.length() > 0.3:
			sm.set_shader_parameter("dir", hv.normalized())

func _process(_dt: float) -> void:
	if p == null:
		return
	if not active:
		breath = minf(1.0, breath + _dt / REFILL_S)
	var cam: Camera3D = p.cam
	_tint.visible = active and cam != null and cam.global_position.y < WATER_Y - 0.05

func _anim(v: float, sp: float) -> void:
	var a := "SwimIdle"
	if down_held:
		a = "SwimDown"
	elif under and (up_held or _up_t > 0.0):
		a = "SwimUp"
	elif under:
		a = "SwimUnder" if v > 0.4 else "SwimUp"
	elif v > 0.4:
		a = "Swim"
	p._play(a, 0.3)
	if p.ap:
		p.ap.speed_scale = clampf(v / maxf(sp, 0.1) * 1.1, 0.6, 1.4) if a in ["Swim", "SwimUnder"] else 1.0

func _breath(dt: float) -> void:
	if under:
		breath = maxf(0.0, breath - dt / BREATH_S)
		if breath <= 0.0:
			p.drown_hurt(DROWN_DPS * dt)
	else:
		breath = minf(1.0, breath + dt / REFILL_S)
