// Mar: azul do jogo, levemente transparente, com ondinhas e brilho do sol
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform vec3 col = vec3(0.184, 0.435, 0.604);
varying vec3 wp;
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 p = wp.xz * 0.12;
	float t = TIME * 0.35;
	float a = n(p + vec2(t, t * 0.7)) + 0.5 * n(p * 2.7 - vec2(t, -t));
	float b = n(p + vec2(0.07, 0.0) + vec2(t, t * 0.7)) + 0.5 * n((p + vec2(0.07, 0.0)) * 2.7 - vec2(t, -t));
	float c = n(p + vec2(0.0, 0.07) + vec2(t, t * 0.7)) + 0.5 * n((p + vec2(0.0, 0.07)) * 2.7 - vec2(t, -t));
	vec3 nw = normalize(vec3((a - b) * 0.35, 1.0, (a - c) * 0.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 0.12;
	METALLIC = 0.3;
	ALPHA = 0.82;
}
