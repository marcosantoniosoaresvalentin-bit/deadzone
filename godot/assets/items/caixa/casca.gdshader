// CASCA DA CAIXA (caixa_tela.gd): a textura do modelo da caixa com a pintura trocada pela cor de cada caixa (a sombra,
// o desgaste e os riscos da pintura de origem ficam) e, nas caixas do 1º ao 3º lugar do ranking, o metal em ouro,
// cromo ou cobre. Mesma conta das imagens das caixas (tools/caixas_ranking.py).
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_cor : filter_linear_mipmap, repeat_disable;     // sem source_color: a conta é no sRGB
uniform sampler2D tex_relevo : hint_normal, filter_linear_mipmap, repeat_disable;
uniform vec3 pintura = vec3(0.7, 0.12, 0.1);      // cor da pintura (sRGB)
uniform int metal = 0;                            // 0 = o metal do modelo, 1 = ouro, 2 = cromo, 3 = cobre
uniform float pulso = 0.0;                        // brilho passando na pintura (caixa nova chegando)

vec3 linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	vec3 c = texture(tex_cor, UV).rgb;
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / (mx + 1e-4);
	float w = smoothstep(0.16, 0.38, sat);                // quanto é pintura (o resto é metal)
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 tinta = pintura * (mx / 0.451);
	if (max(pintura.r, max(pintura.g, pintura.b)) < 0.2) {
		tinta = tinta * 1.5 + lum * 0.06;                  // pintura preta: ainda aparecem os detalhes
	}
	tinta = clamp(tinta, 0.0, 1.0);
	vec3 met = c;
	if (metal == 1) {
		met = clamp(lum * vec3(1.38, 1.08, 0.52) + vec3(0.06, 0.035, 0.0), 0.0, 1.0);
	} else if (metal == 2) {
		met = clamp(clamp((lum - 0.45) * 1.3 + 0.6, 0.0, 1.0) * vec3(0.96, 0.99, 1.06), 0.0, 1.0);
	} else if (metal == 3) {
		met = clamp(lum * vec3(1.25, 0.86, 0.62), 0.0, 1.0);
	}
	ALBEDO = linear(mix(met, tinta, w));
	METALLIC = mix(metal > 0 ? 0.3 : 0.12, 0.0, w);
	ROUGHNESS = mix(metal > 0 ? 0.3 : 0.46, 0.62, w);
	NORMAL_MAP = texture(tex_relevo, UV).rgb;
	EMISSION = linear(pintura) * pulso * 0.6;
}
