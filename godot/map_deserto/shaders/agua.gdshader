// Lago do oásis: água verde-azulada, um pouco transparente, com ondinhas leves e brilho do sol
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform vec3 col = vec3(0.06, 0.2, 0.21);
varying vec3 wp;
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// ruído com a inclinação (x = valor, yz = derivada): normal das ondinhas sem muitas contas
vec3 nd(vec2 p){ vec2 i = floor(p), f = fract(p);
	vec2 u = f*f*(3.0-2.0*f), du = 6.0*f*(1.0-f);
	float a = h(i), b = h(i+vec2(1,0)), c = h(i+vec2(0,1)), d = h(i+vec2(1,1));
	float k = a - b - c + d;
	return vec3(a + (b-a)*u.x + (c-a)*u.y + k*u.x*u.y, du.x*((b-a) + k*u.y), du.y*((c-a) + k*u.x)); }
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 p = wp.xz * 0.35;
	float t = TIME * 0.25;
	vec2 g = nd(p + vec2(t, t * 0.6)).yz + 1.2 * nd(p * 2.3 - vec2(t, -t * 0.8)).yz;
	vec3 nw = normalize(vec3(-0.018 * g.x, 1.0, -0.018 * g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	// água funda e escura; reflexo do céu fraco (com reflexo forte o lago parecia gelo de longe)
	float fr = pow(1.0 - clamp(dot(nw, normalize(CAMERA_POSITION_WORLD - wp)), 0.0, 1.0), 4.0);
	ALBEDO = mix(col, vec3(0.32, 0.46, 0.5), fr * 0.45);
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.22;
	ALPHA = 0.9;
}
