// Paraquedas de carga do airdrop (scripts/drop_chute.gd): o velame redondo, com todo o movimento do pano feito aqui
// (barato no celular: a malha é uma só, guardada, e a CPU só manda poucos números). A conta do pano é a do
// drop_chute.gdshaderinc (as linhas, drop_chute_linhas.gdshader, usam a mesma).
//  - abertura (uOpen: -1..0 a vela saindo do pacote, 0..1 enchendo, passa um pouco de 1 e volta = tranco): sai como uma
//    vela comprida e estreita, o topo enche primeiro e o ar desce até a bainha, que tremula enquanto enche;
//  - descendo: o velame respira (pulso pequeno no raio, a cúpula baixa um pouco quando abre mais) e uma ondinha corre
//    na bainha;
//  - pouso (uDown 0 -> 1): perde a pressão (a cúpula achata, uns gomos amassam antes dos outros), vira uma tira larga
//    e amassada (o respiro fecha num nó) e deita no plano do chão (uGround, já no espaço do paraquedas): pano mole,
//    rente ao chão na bainha e nas beiradas, dobras baixas, uma bolsa de ar baixa no meio, rugas e o pano junto do chão
//    mais escuro.
// Não recebe sombra (pano de uma camada só: a própria sombra viraria listras); faz sombra no chão.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;

#include "res://assets/vehicles/drop_chute.gdshaderinc"

uniform vec3 col_a : source_color = vec3(0.82, 0.57, 0.01);      // amarelo-sinal (aceso pelo sol fica ~#F2B705)
uniform vec3 col_b : source_color = vec3(0.12, 0.155, 0.22);     // azul-grafite
uniform vec3 col_trim : source_color = vec3(0.93, 0.93, 0.9);    // faixas brancas (bainha e aro do respiro)
uniform float transl = 0.3;            // quanto do sol atravessa o pano (clarão leve contra o sol)

varying vec3 vInfo;      // u (volta 0..1), v (bainha 0 .. respiro 1; > 1 no aro), raio de repouso
varying float vFlat;     // 0..1: deitado no chão
varying vec2 vPlane;     // posição no chão do mundo (x, z): as dobras
varying float vH;        // deitado: altura do pano acima do chão
varying vec3 vNw;        // deitado: normal (no mundo) do pano mole

// rugas finas do pano deitado (altura, m): vincos atravessados no comprimento do monte (al = eixo do monte no chão)
float rugas(vec2 q, vec2 al) {
	float a = dot(q, al);
	float b = dot(q, vec2(-al.y, al.x));
	return 0.022 * sin(a * 8.0 + sin(b * 1.9 + uSeed) * 1.6)
		+ 0.012 * sin(a * 4.7 - b * 5.3 + uSeed * 3.0)
		+ 0.007 * sin(b * 12.0 + a * 3.1 + uSeed * 1.3);
}

void vertex() {
	vFlat = 0.0;
	vPlane = vec2(0.0);
	vH = 1.0;
	vNw = vec3(0.0, 1.0, 0.0);
	vInfo = vec3(UV, 1.0);
	if (live) {
		float th = UV.x * TAU;
		float v = UV.y;
		vec3 n = NORMAL;
		float rr = length(VERTEX.xz);
		// estufado do gomo: na cor do vértice (r), 0 nas costuras e 1 no meio do gomo
		float lb = clamp(COLOR.r, 0.0, 1.0);
		vec3 p = shape(VERTEX, th, min(v, 1.0), lb, MODEL_MATRIX, n, vFlat, vPlane, vH);
		VERTEX = p;
		NORMAL = n;
		vNw = normalize(mat3(MODEL_MATRIX) * n);
		vInfo = vec3(UV.x, v, rr);
	}
}

void fragment() {
	float g = vInfo.x * 16.0;
	float gi = floor(g);
	float f = g - gi;
	vec3 col = mix(col_a, col_b, mod(gi, 2.0));
	// costuras (fita de ~2,5 cm um pouco mais escura) e um leve sombreado do pano junto delas
	float sw = 0.025 / max(vInfo.z * TAU / 16.0, 0.04);
	float sd = min(f, 1.0 - f);
	float aa = fwidth(g) * 0.7;
	float seam = 1.0 - smoothstep(sw - aa, sw + aa, sd);
	col *= mix(1.0, 0.66, seam) * mix(0.9, 1.0, smoothstep(0.0, 0.25, sd));
	// faixas brancas: bainha e aro do respiro
	float v = vInfo.y;
	float av = fwidth(v) * 0.7;
	float trim = max(1.0 - smoothstep(0.03 - av, 0.03 + av, v), smoothstep(0.955 - av, 0.955 + av, v));
	col = mix(col, col_trim, trim);
	ALBEDO = col;
	ROUGHNESS = 0.7;                         // aqui é o quanto a luz "dobra" no pano (lambert wrap)
	BACKLIGHT = col * transl;                // o sol atravessa o pano (visto de baixo, contra o sol)
	AO = FRONT_FACING ? 1.0 : mix(0.95, 0.72, clamp(v, 0.0, 1.0));    // dentro da cúpula chega menos céu
	AO_LIGHT_AFFECT = 0.0;
	if (vFlat > 0.0) {
		// deitado: a normal do pano mole (dobras e beiradas, do vértice) com rugas finas; vincos e o pano rente ao
		// chão mais escuros (o chão tapa a luz)
		vec3 axw = MODEL_MATRIX[1].xyz;
		vec2 al = normalize(axw.xz + vec2(1e-4, 0.0));
		float e = 0.03;
		float r0 = rugas(vPlane, al);
		vec2 gr = vec2(rugas(vPlane + vec2(e, 0.0), al) - r0, rugas(vPlane + vec2(0.0, e), al) - r0) / e;
		vec3 nw = normalize(normalize(vNw) - vec3(gr.x, 0.0, gr.y));
		vec3 nv = (VIEW_MATRIX * vec4(nw, 0.0)).xyz;
		NORMAL = normalize(mix(NORMAL, nv, vFlat));
		float occ = mix(0.58, 1.0, smoothstep(0.012, 0.1, vH));
		occ *= mix(0.8, 1.0, smoothstep(-0.025, 0.015, r0));
		ALBEDO *= mix(1.0, occ, vFlat);
		BACKLIGHT *= 1.0 - vFlat;
		AO = mix(AO, 1.0, vFlat);
	}
}
