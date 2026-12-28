// BRASAS E FAÍSCAS SOLTAS da Águia de Fogo (CPUParticles3D no mundo, scripts/aguia_fogo.gd): cada partícula é um
// quadrado virado para a câmera e esticado no sentido em que ela anda (2:1; as partículas alinham o Y com a
// velocidade), um pontinho quente com halo que pisca de leve; o halo cai a zero longe da borda e só soma luz. A cor e o apagar vêm do degradê da partícula (COLOR, no
// espaço linear): miolo laranja-amarelo esfriando para o vermelho até sumir; nada de branco. A brasa tapa bem o fundo:
// contra o céu ou o palco escuro ela continua laranja.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float tapa = 0.85;        // quanto tapa o fundo (0 = só soma luz)

varying float v_pisca;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 vd = normalize(CAMERA_POSITION_WORLD - c);
	// o sentido do movimento (o Y da partícula) na tela: esticada nele; vista bem de frente para ele, redonda
	vec3 ey = MODEL_MATRIX[1].xyz;
	float le = length(ey);
	ey = le > 1e-6 ? ey / le : INV_VIEW_MATRIX[1].xyz;
	vec3 ex = cross(ey, vd);
	float lx = length(ex);
	float k = smoothstep(0.2, 0.6, lx);
	ex = lx > 1e-4 ? ex / lx : INV_VIEW_MATRIX[0].xyz;
	vec3 ey2 = cross(vd, ex);
	// (eixos sempre em ângulo reto e virados para a câmera: o quadrado nunca entorta)
	vec3 Y = mix(INV_VIEW_MATRIX[1].xyz, ey2, k);
	Y = normalize(Y - vd * dot(Y, vd));
	vec3 X = cross(Y, vd);
	float alonga = mix(1.0, 2.0, k);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(X * s * mix(1.0, 0.8, k), 0.0), vec4(Y * s * alonga, 0.0), vec4(vd * s, 0.0), vec4(c, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	v_pisca = 0.78 + 0.22 * sin(TIME * 19.0 + dot(c, vec3(41.0, 23.0, 37.0)));
}

void fragment() {
	vec2 p = UV - 0.5;
	float d = length(p) * 2.0;
	// o halo cai a zero bem antes da borda do quadrado (nenhuma borda reta aparece)
	float k = exp(-d * d * 7.0) * (1.0 - smoothstep(0.55, 0.9, d));
	float miolo = exp(-d * d * 24.0);
	// miolo #FFB347 (no linear), nunca mais claro que isso
	vec3 col = mix(COLOR.rgb, vec3(1.0, 0.45, 0.065), miolo * 0.7);
	float a = k * COLOR.a * v_pisca;
	ALBEDO = col * a * (1.0 + 0.2 * miolo);
	// só o miolo tapa o fundo; o halo só soma luz (no chão claro não vira uma placa pálida)
	ALPHA = clamp(a * tapa * miolo, 0.0, 1.0);
}
