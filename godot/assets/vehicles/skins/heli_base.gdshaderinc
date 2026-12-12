// Base das skins do helicóptero (helicopter.glb) feitas por posição. O helicóptero é uma malha só com atlas de
// fotogrametria, então pinta pela posição em metros. Nariz em +z (bico em z 6,75), cauda em z -6,75; esquis no
// y 0..0,3 (|x| 1,15..1,5); cabine de z 5,5 a -0,8 (barriga em y 0,5, teto em y 2,6..3,1, capô do motor até y 3,5
// em z 1..2); cone de cauda de z -0,8 a -4,8 (y 1,0..2,3); estabilizador em z -3,6..-4,7 (|x| até 1,24); rotor de
// cauda carenado centrado em z -5,74, y 2,15, e deriva até y 4,18 em z -6,2. Os vidros são achados pela cor da
// textura (azulados).
uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform float part = 0.0;     // 0 corpo, 1 rotor principal, 2 rotor de cauda
varying vec3 P;
varying vec3 N;

// a skin pode mexer na malha (P continua a posição original): #define DESLOCA e vec3 desloca(vec3 v) antes do include
void vertex() {
	P = VERTEX;
	N = NORMAL;
#ifdef DESLOCA
	VERTEX = desloca(VERTEX);
#endif
}

const vec2 HUB = vec2(0.0, 1.724);    // eixo do rotor principal (x, z)
const vec2 FAN = vec2(-5.74, 2.15);   // eixo do rotor de cauda (z, y)

// vidro (azulado na textura)
float vidro(vec3 t) {
	return smoothstep(0.02, 0.06, t.b - t.r);
}

// sombreado vindo da textura original: só o detalhe fino (emendas, rebites, grades), sem as manchas grandes
float relevo(vec2 uv) {
	float l = sqrt(dot(texture(base_tex, uv).rgb, vec3(0.3, 0.59, 0.11)));
	float lb = sqrt(dot(textureLod(base_tex, uv, 5.0).rgb, vec3(0.3, 0.59, 0.11)));
	return clamp(0.94 + (l - lb) * 1.5 + (lb - 0.3) * 0.2, 0.55, 1.2);
}

// distância ao eixo do rotor principal e do rotor de cauda
float r_rotor() {
	return length(P.xz - HUB);
}
float r_fan() {
	return length(P.zy - FAN);
}

// esquis e pernas do trem de pouso
bool no_trem(vec3 p) {
	return p.y < 0.6 && abs(p.x) > 1.05;
}

// tubos do escapamento (ficam no metal da textura)
bool no_escape(vec3 p) {
	return p.z < -0.15 && p.z > -1.4 && p.y > 2.35 && p.y < 3.15 && abs(p.x) > 0.45;
}

// estabilizador horizontal (fora do cone de cauda)
bool no_estab(vec3 p) {
	return p.z < -3.55 && p.z > -4.75 && abs(p.x) > 0.42;
}

// linha antisserrilhada: 1 onde |d| < larg
float linha(float d, float larg) {
	float fw = max(fwidth(d), 1e-4);
	return 1.0 - smoothstep(larg - fw * 0.75, larg + fw * 0.75, abs(d));
}

// degrau antisserrilhado: 0 antes de a, 1 depois
float passo(float a, float v) {
	float fw = max(fwidth(v), 1e-4);
	return smoothstep(a - fw * 0.75, a + fw * 0.75, v);
}
