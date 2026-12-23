extends SkeletonModifier3D
## Personagem de capacete: a cada quadro, depois da animação e dos ossos moles do cabelo (scripts/softbones.gd), manda
## para o shader do corpo (assets/equip/cabelo_capacete.gdshader) a pose da cabeça e a inversa. O shader usa isso para
## trazer cada vértice de volta ao referencial da cabeça e apertar o cabelo para dentro do casco.
## Cabeça escondida (1ª pessoa: osso encolhido, o capacete some junto): desliga o aperto.

var body: MeshInstance3D
var hi := -1
var bind := Transform3D()
var _ult := Transform3D()   # pose da cabeça do último envio ao shader
var _lig := -1.0            # último sq_liga enviado (-1 = nenhum)


func liga(corpo: MeshInstance3D, osso: int, pose_ligacao: Transform3D) -> void:
	body = corpo
	hi = osso
	bind = pose_ligacao
	_lig = -1.0


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or body == null or hi < 0 or not is_instance_valid(body):
		return
	# roda depois dos outros modificadores (hold.gd gira o pescoço e a cabeça na mira e encolhe a cabeça na 1ª pessoa)
	for i in range(get_index() + 1, sk.get_child_count()):
		if sk.get_child(i) is SkeletonModifier3D:
			_pro_fim.call_deferred()
			break
	# personagem escondido (longe, fora da partida): nada a passar para o shader
	if not body.is_visible_in_tree():
		return
	var S := sk.get_bone_global_pose(hi) * bind
	if S.basis.get_scale().x < 0.3:
		if _lig != 0.0:
			_lig = 0.0
			body.set_instance_shader_parameter("sq_liga", 0.0)
		return
	if _lig == 1.0 and S == _ult:
		return          # cabeça igual à do último envio: o shader já tem esses valores
	_ult = S
	_lig = 1.0
	body.set_instance_shader_parameter("sq_liga", 1.0)     # vai junto com a pose, como antes (se o material trocar, volta sozinho)
	var I := S.affine_inverse()
	body.set_instance_shader_parameter("sq_s0", Vector4(S.basis.x.x, S.basis.y.x, S.basis.z.x, S.origin.x))
	body.set_instance_shader_parameter("sq_s1", Vector4(S.basis.x.y, S.basis.y.y, S.basis.z.y, S.origin.y))
	body.set_instance_shader_parameter("sq_s2", Vector4(S.basis.x.z, S.basis.y.z, S.basis.z.z, S.origin.z))
	body.set_instance_shader_parameter("sq_i0", Vector4(I.basis.x.x, I.basis.y.x, I.basis.z.x, I.origin.x))
	body.set_instance_shader_parameter("sq_i1", Vector4(I.basis.x.y, I.basis.y.y, I.basis.z.y, I.origin.y))
	body.set_instance_shader_parameter("sq_i2", Vector4(I.basis.x.z, I.basis.y.z, I.basis.z.z, I.origin.z))


func _pro_fim() -> void:
	var sk := get_parent()
	if sk and get_index() < sk.get_child_count() - 1:
		sk.move_child(self, -1)
