// Velame do paraquedas (asa "ram-air" com linhas), com o movimento feito aqui no shader (barato no celular):
//  - abertura: sai amassado e estreito, infla e dá um pequeno "tranco" até abrir de vez (uOpen 0 -> 1);
//  - vento: o tecido ondula o tempo todo, mais no bordo de fuga;
//  - curva: o lado de dentro abaixa o bordo de fuga (freio) — uTurn -1..1;
//  - mergulho: o bordo de ataque desce um pouco — uDive 0..1.
// Espaço do velame: origem onde as linhas se encontram (fica no ombro do jogador), x = envergadura,
// y = para cima, z = frente (bordo de ataque). O modelo vem em outro espaço (frente em -X): converte aqui.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float uT = 0.0;
uniform float uOpen = 1.0;
uniform float uTurn = 0.0;
uniform float uDive = 0.0;
uniform vec3 colA : source_color = vec3(0.91, 0.455, 0.176);
uniform vec3 colB : source_color = vec3(0.95, 0.95, 0.95);
uniform bool lines = false;
// skin (inventário): arte do velame visto de cima, esticada na envergadura (u) e na corda (v = 0 no bordo de ataque)
uniform sampler2D skin_tex : source_color, filter_linear_mipmap;
uniform bool skinned = false;
uniform vec3 line_col : source_color = vec3(0.0);
uniform vec3 under_mid : source_color = vec3(0.055, 0.04, 0.047);   // embaixo: meio
uniform vec3 under_edge : source_color = vec3(0.47, 0.055, 0.063);  // embaixo: pontas e bordo de fuga
// efeito animado da skin lendária: 1 = sol nascente (raios finos girando em volta do sol no meio do bordo de
// fuga, ondas de luz saindo dele, o sol pulsando e estrelas piscando nas pontas)
uniform float fx = 0.0;
varying vec2 cuv;
varying float outw;   // > 0: face de fora (em cima) do velame

const float H = 6.6;
const float SP = 4.6;
const vec3 C = vec3(-0.196, -6.485, 0.0);

void vertex() {
	vec3 m = VERTEX - C;
	vec3 p = vec3(m.z, m.y, -m.x);
	cuv = vec2(0.5 - p.x / (SP * 2.0), (1.09 - p.z) / 2.59);   // visto de cima e de trás: esquerda da arte = esquerda
	outw = dot(vec3(NORMAL.z, NORMAL.y, -NORMAL.x), normalize(p));
	float wy = clamp(p.y / H, 0.0, 1.0);
	float w = wy * wy;
	float sx = clamp(p.x / SP, -1.0, 1.0);
	float ch = clamp((1.3 - p.z) / 2.6, 0.0, 1.0);
	float o = uOpen;
	p.y += (sin(uT * 3.1 + p.x * 0.9) * 0.05 + sin(uT * 7.7 + p.x * 2.3 + p.z * 3.0) * 0.028 * ch) * w;
	p.z += sin(uT * 5.3 + p.x * 1.7) * 0.045 * ch * w;
	float br = max(0.0, uTurn * sx);
	p.y -= br * ch * 1.1 * w;
	p.z += br * ch * 0.35 * w;
	p.y -= uDive * 0.12 * (1.0 - ch) * w;
	p.x *= mix(0.16, 1.0, clamp(o, 0.0, 1.15));
	p.y = mix(p.y * 0.5 + 2.2 * w, p.y, clamp(o, 0.0, 1.0));
	p += vec3(sin(p.y * 3.1 + uT * 21.0), sin(p.x * 2.3 + uT * 17.0) * 0.6, cos(p.x * 3.7 + uT * 23.0)) * 0.42 * (1.0 - clamp(o, 0.0, 1.0)) * w;
	VERTEX = vec3(-p.z, p.y, p.x) + C;
}

void fragment() {
	vec3 t = texture(tex, UV).rgb;
	vec3 col = t;
	if (!lines) {
		float mx = max(max(t.r, t.g), t.b);
		float sat = mx - min(min(t.r, t.g), t.b);
		float orange = smoothstep(0.25, 0.45, t.g) * step(0.3, sat);
		col = mix(colB, mix(colA, colA * 0.78 + colB * 0.12, orange), smoothstep(0.2, 0.45, sat));
	}
	vec3 fxe = vec3(0.0);
	if (skinned) {
		if (lines) {
			col = mix(t, line_col, 0.85);
		} else if (outw * (FRONT_FACING ? 1.0 : -1.0) > 0.0) {
			col = texture(skin_tex, cuv).rgb;             // desenho só em cima
			if (fx > 0.5) {
				// sol: centro e raio iguais aos da arte (tools/make_chutes_lote3.py), em unidades da corda
				vec2 q = vec2((cuv.x - 0.5) * 3.5556, cuv.y - 1.0417);
				float r = length(q);
				float a = atan(q.x, -q.y);
				float fade = smoothstep(0.24, 0.42, r) * (1.0 - smoothstep(0.8, 1.9, r));
				float raios = pow(0.5 + 0.5 * sin(a * 14.0 + TIME * 0.3), 10.0);
				float raios2 = pow(0.5 + 0.5 * sin(a * 23.0 - TIME * 0.22 + 1.3), 14.0);
				float onda = 0.6 + 0.4 * sin(r * 16.0 - TIME * 1.4);
				float luz = (raios * 0.7 + raios2 * 0.45) * fade * onda;
				float nucleo = 1.0 - smoothstep(0.2, 0.3, r);
				float pulso = 0.75 + 0.25 * sin(TIME * 1.7);
				col += vec3(1.0, 0.78, 0.42) * luz * 0.35;
				fxe = vec3(1.0, 0.72, 0.32) * (luz * 0.55 + nucleo * pulso * 0.9);
				// estrelas piscando longe do sol
				vec2 g = cuv * vec2(150.0, 42.0);
				vec2 cel = floor(g);
				float h = fract(sin(dot(cel, vec2(12.9898, 78.233))) * 43758.5453);
				float pis = step(0.965, h) * pow(0.5 + 0.5 * sin(TIME * (2.0 + h * 3.0) + h * 60.0), 6.0);
				float pt = 1.0 - smoothstep(0.06, 0.2, length(fract(g) - 0.5));
				fxe += vec3(1.0, 0.95, 0.85) * pis * pt * smoothstep(1.25, 1.6, r) * 1.6;
			}
		} else {
			// embaixo: só o fundo liso da skin (uma cor no meio, outra nas pontas e atrás)
			float e = clamp(abs(cuv.x - 0.5) * 2.0 - 0.45, 0.0, 1.0) / 0.55;
			float tr = clamp(cuv.y - 0.55, 0.0, 1.0) / 0.45;
			col = mix(under_mid, under_edge, clamp(e * e * 0.9 + tr * tr * 0.55, 0.0, 1.0));
		}
	}
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.05;                                  // tecido fosco: não espelha o céu
	BACKLIGHT = lines ? vec3(0.0) : col * 0.55;     // o tecido deixa passar luz (visto de baixo, contra o sol)
	if (skinned && !lines) {
		EMISSION = col * col * 0.2 + fxe;           // skin: as cores fortes do desenho brilham um pouco
	}
}
