// Base das skins do avião (plane.glb) feitas por posição: cada peça do modelo tem escala própria, então o material
// recebe a transformação da peça até a raiz (xf) e pinta em metros. Nariz em z -11,2, cauda em z 17,8, asa em
// x -19,8..19,9 (em cima, y 4,1..4,7), motores em x ±5,1 e ±10,2 (embaixo da asa, y 2,3..3,9, hélices em z -3,8..-2,9),
// leme de y 4,5 a 11,6 (z 10,7..17), estabilizadores em y 4,0..4,5 (z 14,8..16,3, x até ±7,8).
uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform mat4 xf;
uniform float body = 1.0;        // fuselagem (material "Main")
uniform float glass = 0.0;       // vidros
uniform float prop = 0.0;        // hélice (as 4 peças das hélices)
uniform vec3 prop_c = vec3(0.0); // centro da hélice (raiz do modelo)
varying vec3 P;
varying vec3 N;

void vertex() {
	P = (xf * vec4(VERTEX, 1.0)).xyz;
	N = normalize(mat3(xf) * NORMAL);
}

// manchas da textura original bem borradas (some com letras e insígnias): sombreado suave
float sombra(vec3 t) {
	float l = dot(t, vec3(0.3, 0.59, 0.11));
	return 0.84 + (l - 0.4) * 0.5;
}

// a peça é fuselagem? (as carenagens do trem de pouso, coladas embaixo, também)
bool na_fus(vec3 p) {
	return body > 0.5 || glass > 0.5 || (abs(p.x) < 3.2 && p.y < 2.8);
}

// cauda: leme e estabilizadores
bool na_cauda(vec3 p) {
	return p.z > 10.5 && p.y > 3.8;
}

// fundo e topo da fuselagem em cada z (a barriga sobe na rampa de carga)
float fus_bot(float z) {
	return z < 7.0 ? 0.12 : (z < 10.0 ? 0.12 + (z - 7.0) * 0.81 : 2.55 + (z - 10.0) * 0.235);
}
float fus_top(float z) {
	return z < -8.0 ? mix(2.87, 4.36, clamp((z + 11.0) / 3.0, 0.0, 1.0)) : 4.4;
}

// linha fina repetida (emendas de chapa), com antisserrilhado e sumindo de longe
float emenda(float v, float periodo, float larg) {
	float d = abs(fract(v / periodo + 0.5) - 0.5) * periodo;
	float fw = max(fwidth(v), 1e-4);
	float a = 1.0 - smoothstep(larg, larg + fw * 1.5, d);
	return a * (1.0 - smoothstep(larg * 2.0, larg * 8.0, fw));
}

// vidro de verdade (as duas janelinhas de baixo do bico viram pintura)
float vidro(vec3 p) {
	return glass * (p.y < 2.5 && p.z < -9.5 ? 0.0 : 1.0);
}

// motores (nacelas embaixo da asa, em x ±5,1 e ±10,2)
bool na_nacela(vec3 p) {
	float ax = abs(p.x);
	float xc = ax < 7.65 ? 5.12 : 10.25;
	return abs(ax - xc) < 0.66 && p.y < 3.82;
}
