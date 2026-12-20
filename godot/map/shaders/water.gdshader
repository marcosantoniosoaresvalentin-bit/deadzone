// Mar: azul do jogo, levemente transparente, com ondinhas e brilho do sol
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform vec3 col = vec3(0.184, 0.435, 0.604);
varying vec3 wp;
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// ruído com a inclinação dele (x = valor, yz = derivada em x e em y): a normal das ondinhas sai da
// inclinação de 2 ruídos, em vez da diferença de 6 (era 24 senos por pixel no mar, que cobre a tela no avião)
vec3 nd(vec2 p){ vec2 i = floor(p), f = fract(p);
	vec2 u = f*f*(3.0-2.0*f), du = 6.0*f*(1.0-f);
	float a = h(i), b = h(i+vec2(1,0)), c = h(i+vec2(0,1)), d = h(i+vec2(1,1));
	float k = a - b - c + d;
	return vec3(a + (b-a)*u.x + (c-a)*u.y + k*u.x*u.y, du.x*((b-a) + k*u.y), du.y*((c-a) + k*u.x)); }
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 p = wp.xz * 0.12;
	float t = TIME * 0.35;
	// (a - b) * 0.35 com b a 0,07 de distância era -0,07 * 0,35 * inclinação; a 2ª camada (2,7x mais fina, metade da
	// altura) entra com 0,5 * 2,7
	vec2 g = nd(p + vec2(t, t * 0.7)).yz + 1.35 * nd(p * 2.7 - vec2(t, -t)).yz;
	vec3 nw = normalize(vec3(-0.0245 * g.x, 1.0, -0.0245 * g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 0.12;
	METALLIC = 0.3;
	ALPHA = 0.82;
}
