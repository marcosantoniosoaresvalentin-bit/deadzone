shader_type spatial;
// Corpo da personagem de capacete: o mesmo material dela (cor, aspereza no verde, relevo; frente e verso), mais o
// cabelo apertado para dentro do casco (assets/equip/aperto_capacete.gdshaderinc). Só fica no corpo enquanto ela usa
// capacete (scripts/equip.gd), um material por nível de capacete.
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D texture_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D texture_roughness : hint_roughness_g, filter_linear_mipmap, repeat_enable;
uniform sampler2D texture_normal : hint_roughness_normal, filter_linear_mipmap, repeat_enable;

#include "res://assets/equip/aperto_capacete.gdshaderinc"

void vertex() {
	aperta_capacete(VERTEX);
}

void fragment() {
	vec2 base_uv = UV;
	ALBEDO = texture(texture_albedo, base_uv).rgb;
	METALLIC = 0.0;
	ROUGHNESS = texture(texture_roughness, base_uv).g;
	SPECULAR = 0.5;
	NORMAL_MAP = texture(texture_normal, base_uv).rgb;
	NORMAL_MAP_DEPTH = 1.0;
}
