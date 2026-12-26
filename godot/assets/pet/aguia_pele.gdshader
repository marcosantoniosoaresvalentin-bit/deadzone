// Águia com esqueleto (assets/pet/aguia_rig.glb): os ossos já dobram a malha; aqui só a pele (cor, rugosidade e relevo).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;

void fragment() {
	vec4 c = texture(tex_albedo, UV);
	vec3 mr = texture(tex_orm, UV).rgb;
	ALBEDO = c.rgb;
	ROUGHNESS = mr.g;
	METALLIC = mr.b;
	NORMAL_MAP = texture(tex_normal, UV).rgb;
}
