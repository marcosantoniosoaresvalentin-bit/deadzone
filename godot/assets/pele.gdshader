shader_type spatial;
// Pele do personagem masculino (corpo e cabeça): o mesmo visual do material padrão (cor, relevo e aspereza),
// mas a tangente do relevo vem da pose de descanso (CUSTOM0/CUSTOM1, gravadas no human.glb) e gira junto com a
// normal animada. No modo compatibilidade o Godot não anima a tangente da malha com esqueleto (ela chega fixa),
// e o relevo ficava com manchas em forma de triângulo.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_cor : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_relevo : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_aspereza : hint_roughness_g, filter_linear_mipmap, repeat_disable;

varying vec3 n_malha;   // normal da malha, sem o relevo (para a luz de trás)

// de capacete: o cabelo de cima é apertado para dentro do casco (só no material da cabeça de um nível de capacete)
#include "res://assets/equip/aperto_capacete.gdshaderinc"

void vertex() {
	aperta_capacete(VERTEX);
	vec3 tb = CUSTOM0.xyz;                  // tangente em descanso
	vec3 nb = vec3(CUSTOM0.w, CUSTOM1.xy);  // normal em descanso
	vec3 n = normalize(NORMAL);             // normal já animada
	// menor rotação que leva a normal de descanso até a animada, aplicada à tangente
	float c = dot(nb, n);
	vec3 v = cross(nb, n);
	vec3 t = tb * c + cross(v, tb) + v * (dot(v, tb) / max(1.0 + c, 0.0001));
	t = normalize(t - n * dot(n, t));
	TANGENT = t;
	BINORMAL = cross(n, t);                 // o relevo foi gravado com w = +1 em todos os vértices
}

void fragment() {
	ALBEDO = texture(tex_cor, UV).rgb;
	ROUGHNESS = texture(tex_aspereza, UV).g;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	n_malha = NORMAL;
	NORMAL_MAP = texture(tex_relevo, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
}

// A mesma luz do Godot (difusa Burley + especular GGX), com um ajuste: a luz que vem de trás da superfície da
// malha não acende o relevo. Sem isso, uma luz por trás (contorno do saguão, sol de frente para a câmera) deixava
// riscos brancos nos fios do cabelo e na linha do ombro.
void light() {
	float NdotL = min(dot(NORMAL, LIGHT), 1.0);
	float cNdotL = max(NdotL, 0.0);
	float cNdotV = max(dot(NORMAL, VIEW), 1e-4);
	vec3 H = normalize(VIEW + LIGHT);
	float cNdotH = clamp(dot(NORMAL, H), 0.0, 1.0);
	float cLdotH = clamp(dot(LIGHT, H), 0.0, 1.0);
	float r = ROUGHNESS;
	float fd90 = 2.0 * cLdotH * cLdotH * r - 0.5;
	float difusa = (1.0 / PI) * (1.0 + fd90 * pow(1.0 - cNdotV, 5.0)) * (1.0 + fd90 * pow(1.0 - cNdotL, 5.0)) * cNdotL;
	float a = r * r;
	float k = a / (1.0 - cNdotH * cNdotH + cNdotH * a * cNdotH * a);
	float D = k * k / PI;
	float G = 0.5 / mix(2.0 * cNdotL * cNdotV, cNdotL + cNdotV, a);
	float F = 0.04 + 0.96 * pow(1.0 - cLdotH, 5.0);   // SPECULAR 0.5: f0 = 0.04
	float especular = cNdotL * D * F * G;
	float frente = smoothstep(-0.05, 0.2, dot(normalize(n_malha), LIGHT));
	DIFFUSE_LIGHT += LIGHT_COLOR * difusa * ATTENUATION * frente;
	SPECULAR_LIGHT += LIGHT_COLOR * especular * ATTENUATION * SPECULAR_AMOUNT * frente;
}
