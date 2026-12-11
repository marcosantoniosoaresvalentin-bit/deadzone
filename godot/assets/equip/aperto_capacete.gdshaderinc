// Cabelo apertado para dentro do capacete (personagem feminina: assets/equip/cabelo_capacete.gdshader; masculino:
// assets/pele.gdshader na superfície da cabeça). Só age no material de um nível de capacete (sq_ativo, forma do casco
// tirada da malha do capacete: tools/make_capacetes.py) e com a pose da cabeça chegando (sq_liga e as linhas sq_s*/sq_i*,
// mandadas a cada quadro por scripts/cabelo_capacete.gd).
//
// S = osso da cabeça x pose de ligação (leva a malha em descanso para a malha animada). Cada vértice volta para o
// descanso da cabeça (os cachos seguem os ossos deles; aqui conta onde estão em relação à cabeça), entra no referencial
// do casco e, se passa do elipsoide de dentro, é apertado para dentro dele (curva suave: o que está bem dentro não
// mexe). Logo abaixo da borda, dos lados e atrás, o limite abre depressa: o cabelo sai de baixo do casco com o volume
// dele. Na frente (rosto) nada abaixo da borda mexe.
uniform bool sq_ativo = false;
uniform vec3 sq_c;          // centro do casco (malha em descanso, cm)
uniform mat3 sq_m;          // eixos do casco (colunas: esquerda, frente, cima)
uniform vec4 sq_ax;         // semi-eixos: lados, frente, trás, em cima
uniform float sq_azb;       // semi-eixo embaixo
uniform vec4 sq_b0;         // elevação da borda (radianos) em série de cossenos do ângulo: termos 0..3
uniform vec2 sq_b1;         // termos 4 e 5
uniform float sq_dentro = 0.97;   // limite dentro do casco (1 = elipsoide de dentro)
uniform float sq_fora = 1.12;     // limite logo abaixo da borda
uniform float sq_abre = 3.5;      // quanto o limite abre por radiano abaixo da borda

instance uniform float sq_liga = 0.0;
instance uniform vec4 sq_s0;
instance uniform vec4 sq_s1;
instance uniform vec4 sq_s2;
instance uniform vec4 sq_i0;
instance uniform vec4 sq_i1;
instance uniform vec4 sq_i2;

vec3 sq_aplica(vec4 r0, vec4 r1, vec4 r2, vec3 p) {
	return vec3(dot(r0.xyz, p) + r0.w, dot(r1.xyz, p) + r1.w, dot(r2.xyz, p) + r2.w);
}

void aperta_capacete(inout vec3 v) {
	if (!sq_ativo || sq_liga < 0.5) {
		return;
	}
	vec3 q = transpose(sq_m) * (sq_aplica(sq_i0, sq_i1, sq_i2, v) - sq_c);
	float A = q.y >= 0.0 ? sq_ax.y : sq_ax.z;
	float Z = q.z >= 0.0 ? sq_ax.w : sq_azb;
	vec3 n = vec3(q.x / sq_ax.x, q.y / A, q.z / Z);
	float e = length(n);
	if (e < 0.8) {
		return;
	}
	float th = atan(n.x, n.y);
	float ph = asin(clamp(n.z / e, -1.0, 1.0));
	float borda = sq_b0.x + sq_b0.y * cos(th) + sq_b0.z * cos(2.0 * th) + sq_b0.w * cos(3.0 * th)
			+ sq_b1.x * cos(4.0 * th) + sq_b1.y * cos(5.0 * th);
	float d = ph - borda;
	float lado = smoothstep(0.70, 1.13, abs(th)) * (1.0 - smoothstep(0.15, 0.3, -d));
	float lim_baixo = mix(50.0, sq_fora + sq_abre * max(-d, 0.0), lado);
	float lim = mix(lim_baixo, sq_dentro, smoothstep(-0.03, 0.05, d));
	float k = 0.08;
	if (e > lim - k) {
		float f = lim - k * exp(-(e - lim + k) / k);
		v = sq_aplica(sq_s0, sq_s1, sq_s2, sq_c + sq_m * (q * (f / e)));
	}
}
