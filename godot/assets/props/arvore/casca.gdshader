// Tronco e galhos da árvore. Mesmo esquema de nível de detalhe das folhas (folhas.gdshader).
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 cam;
uniform float rmin = 0.0;
uniform float rmax = 100000.0;

void vertex() {
	float dd = distance(MODEL_MATRIX[3].xyz, cam);
	if (dd < rmin || dd >= rmax) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	ALBEDO = texture(tex, UV).rgb;
	ROUGHNESS = 0.95;
}
