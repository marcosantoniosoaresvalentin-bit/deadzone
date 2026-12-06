// Texto em ouro com degradê (claro em cima, escuro embaixo). O contorno escuro do texto fica como está.
shader_type canvas_item;

uniform vec4 c_top : source_color = vec4(1.0, 0.94, 0.64, 1.0);
uniform vec4 c_mid : source_color = vec4(0.95, 0.72, 0.25, 1.0);
uniform vec4 c_bot : source_color = vec4(0.55, 0.35, 0.09, 1.0);
uniform float height = 100.0;
uniform float y0 = 0.0;
varying float yy;
varying float xx;

void vertex() {
	yy = (VERTEX.y - y0) / height;
	xx = VERTEX.x;
}

void fragment() {
	if (COLOR.r > 0.5) {
		float t = clamp(yy, 0.0, 1.0);
		vec3 g = t < 0.5 ? mix(c_top.rgb, c_mid.rgb, t * 2.0) : mix(c_mid.rgb, c_bot.rgb, (t - 0.5) * 2.0);
		// leve brilho riscado, como metal escovado
		g *= 0.92 + 0.08 * sin(yy * 40.0 + xx * 0.05);
		COLOR.rgb = g;
	}
}
