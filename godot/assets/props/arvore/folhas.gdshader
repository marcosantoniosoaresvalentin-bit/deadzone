// Folhas da árvore (placas e a foto de longe): recorte pela transparência, dupla face, balanço no vento
// (COLOR.a = quanto aquela parte balança: zero no tronco, mais na ponta da copa) e um pouco de luz atravessando.
// Cada pé da MultiMesh escolhe o próprio nível de detalhe pela distância até a câmera (cam, posto por
// scripts/arvores.gd): fora de [rmin, rmax) a placa some (todos os vértices no mesmo ponto).
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float cut = 0.45;
uniform float sway = 0.12;      // metros na ponta da copa
uniform vec3 cam;
uniform float rmin = 0.0;
uniform float rmax = 100000.0;

void vertex() {
	float dd = distance(MODEL_MATRIX[3].xyz, cam);
	if (dd < rmin || dd >= rmax) {
		VERTEX = vec3(0.0);
	} else {
		float ph = dot(MODEL_MATRIX[3].xz, vec2(0.13, 0.17));      // cada árvore num tempo diferente
		float w = sin(TIME * 1.3 + ph) * 0.6 + sin(TIME * 2.9 + ph * 1.7 + VERTEX.y * 0.3) * 0.4;
		float k = COLOR.a * COLOR.a * sway;
		VERTEX += vec3(w, 0.0, w * 0.6) * k + vec3(sin(TIME * 5.0 + VERTEX.x * 2.0 + VERTEX.z), 0.0, cos(TIME * 4.3 + VERTEX.z * 2.0)) * k * 0.15;
	}
}

void fragment() {
	vec4 c = texture(tex, UV, -1.5);      // puxa um nível de detalhe a mais: as folhas não viram borrão
	// de longe a textura reduzida (mipmap) fica mais transparente nas bordas: corta menos para não sumir
	if (c.a < mix(cut, cut * 0.75, clamp(-VERTEX.z / 300.0, 0.0, 1.0))) {
		discard;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.18, 0.24, 0.08);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
