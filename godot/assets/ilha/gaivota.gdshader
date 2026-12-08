// Gaivotas (um MultiMesh): as asas batem de vez em quando e planam. COLOR.r = quanto o vértice é asa (0 corpo,
// 1 ponta), COLOR.g = lado (0 esquerda, 1 direita). INSTANCE_CUSTOM.r = fase de cada uma.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform vec4 c_body : source_color = vec4(0.95, 0.95, 0.93, 1.0);
uniform vec4 c_tip : source_color = vec4(0.18, 0.19, 0.21, 1.0);
varying float tipw;
void vertex() {
	float ph = INSTANCE_CUSTOM.r * 6.2831;
	float cyc = mod(TIME * 0.35 + INSTANCE_CUSTOM.r, 1.0);
	float flap = cyc < 0.45 ? sin(TIME * 7.5 + ph) : sin(TIME * 0.8 + ph) * 0.12 + 0.15;
	float side = COLOR.g > 0.5 ? 1.0 : -1.0;
	float a = flap * 0.55 * COLOR.r;
	float x = VERTEX.x;
	VERTEX.y += abs(x) * sin(a) * 1.0;
	VERTEX.x = x * cos(a);
	tipw = smoothstep(0.75, 0.95, COLOR.r);
}
void fragment() {
	ALBEDO = mix(c_body.rgb, c_tip.rgb, tipw);
	ROUGHNESS = 0.8;
}
