shader_type spatial;
// Bota Lunar (lendária): o coturno (tools/build_coturno.gd) com a paleta "lunar" de tools/coturno_tex.py. Igual ao
// coturno.gdshader, mais a luz azul: o R da folha aspereza/metal marca o que acende (frisos da sola, emblema, costuras e a
// faixa da alça) e uma onda de luz corre em volta da bota.
// Como na pele do personagem (assets/pele.gdshader): a tangente do relevo vem da pose de descanso (CUSTOM0/CUSTOM1) e
// gira junto com a normal animada, porque no modo compatibilidade o Godot não anima a tangente de malha com esqueleto.
// CUSTOM1.z = sinal da bitangente (o coturno do pé esquerdo é o espelho do direito).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_cor : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_relevo : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_orm : hint_roughness_g, filter_linear_mipmap, repeat_disable;
uniform vec3 cor_luz : source_color = vec3(0.22, 0.62, 1.0);
uniform float forca = 2.4;

varying vec3 n_malha;   // normal da malha, sem o relevo (para a luz de trás)

void vertex() {
	vec3 tb = CUSTOM0.xyz;                  // tangente em descanso
	vec3 nb = vec3(CUSTOM0.w, CUSTOM1.xy);  // normal em descanso
	vec3 n = normalize(NORMAL);             // normal já animada
	// menor rotação que leva a normal de descanso até a animada, aplicada à tangente
	float c = dot(nb, n);
	vec3 v = cross(nb, n);
	vec3 t = tb * c + cross(v, tb) + v * (dot(v, tb) / max(1.0 + c, 0.0001));
	t = normalize(t - n * dot(n, t));
	TANGENT = t;
	BINORMAL = cross(n, t) * (CUSTOM1.z < 0.0 ? -1.0 : 1.0);
}

void fragment() {
	vec3 orm = texture(tex_orm, UV).rgb;
	ALBEDO = texture(tex_cor, UV).rgb;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	SPECULAR = 0.5;
	n_malha = NORMAL;
	NORMAL_MAP = texture(tex_relevo, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	float onda = 0.5 + 0.5 * sin(TIME * 3.0 - UV.x * 25.0);
	EMISSION = cor_luz * orm.r * (0.35 + 0.65 * onda * onda) * forca;
}

// A mesma luz da pele (difusa Burley + especular GGX): a luz que vem de trás da superfície da malha não acende o relevo.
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
	vec3 f0 = mix(vec3(0.04), ALBEDO, METALLIC);
	vec3 F = f0 + (1.0 - f0) * pow(1.0 - cLdotH, 5.0);
	vec3 especular = cNdotL * D * G * F;
	float frente = smoothstep(-0.05, 0.2, dot(normalize(n_malha), LIGHT));
	DIFFUSE_LIGHT += LIGHT_COLOR * difusa * ATTENUATION * frente;
	SPECULAR_LIGHT += LIGHT_COLOR * especular * ATTENUATION * SPECULAR_AMOUNT * frente;
}
