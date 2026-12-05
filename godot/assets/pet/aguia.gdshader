// Águia: o modelo é uma pose só (asas abertas). As asas, as pernas e a cabeça se mexem aqui:
// ombro e cotovelo batem (flap/flap2), a asa dobra junto do corpo (fold), as pernas recolhem ou
// ficam em pé (leg) e a cabeça gira (head). Coordenadas do modelo: +X bico, +Y cima, Z envergadura.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float flap = 0.0;
uniform float flap2 = 0.0;
uniform float fold = 0.0;
uniform float leg = 0.0;
uniform float head = 0.0;

vec3 rx(vec3 v, float a) { float c = cos(a), s = sin(a); return vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c); }
vec3 ry(vec3 v, float a) { float c = cos(a), s = sin(a); return vec3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c); }
vec3 rz(vec3 v, float a) { float c = cos(a), s = sin(a); return vec3(v.x * c - v.y * s, v.x * s + v.y * c, v.z); }

void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	vec3 t = TANGENT;
	float sd = p.z < 0.0 ? -1.0 : 1.0;
	float az = abs(p.z);
	// asas
	float w = smoothstep(0.10, 0.16, az) * smoothstep(-0.13, -0.07, p.x);
	if (w > 0.0) {
		vec3 q = vec3(p.x, p.y, az);
		vec3 qn = vec3(n.x, n.y, n.z * sd);
		vec3 qt = vec3(t.x, t.y, t.z * sd);
		vec3 PS = vec3(0.03, 0.02, 0.10);
		vec3 PE = vec3(0.04, 0.09, 0.29);
		float we = smoothstep(0.25, 0.33, az);
		float ae = -flap2 * we;
		q = PE + rx(q - PE, ae); qn = rx(qn, ae); qt = rx(qt, ae);
		float as = -flap * w;
		q = PS + rx(q - PS, as); qn = rx(qn, as); qt = rx(qt, as);
		if (fold > 0.0) {
			vec3 r = q - PS;
			float f = fold * w;
			r.y -= max(r.z, 0.0) * 0.55 * f;
			r.z *= mix(1.0, 0.72, f);
			r = rz(r, -1.45 * f); qn = rz(qn, -1.45 * f); qt = rz(qt, -1.45 * f);
			r = ry(r, -1.62 * f); qn = ry(qn, -1.62 * f); qt = ry(qt, -1.62 * f);
			r.z += 0.025 * f;
			r.y += 0.045 * f;
			q = PS + r;
		}
		p = vec3(q.x, q.y, q.z * sd);
		n = vec3(qn.x, qn.y, qn.z * sd);
		t = vec3(qt.x, qt.y, qt.z * sd);
	}
	// pernas (do quadril para baixo)
	float wl = (1.0 - smoothstep(-0.13, -0.10, p.y)) * smoothstep(-0.06, -0.03, p.x) * (1.0 - smoothstep(0.085, 0.1, az));
	if (wl > 0.0) {
		vec3 PH = vec3(0.04, -0.11, 0.0);
		float al = leg * wl;
		p = PH + rz(p - PH, al); n = rz(n, al); t = rz(t, al);
	}
	// cabeça
	float wh = smoothstep(0.11, 0.16, p.x) * (1.0 - smoothstep(0.07, 0.1, az)) * step(-0.08, p.y);
	if (wh > 0.0) {
		vec3 PN = vec3(0.13, 0.0, 0.0);
		float ah = head * wh;
		p = PN + ry(p - PN, ah); n = ry(n, ah); t = ry(t, ah);
	}
	VERTEX = p;
	NORMAL = normalize(n);
	TANGENT = normalize(t);
}

void fragment() {
	vec4 c = texture(tex_albedo, UV);
	vec3 mr = texture(tex_orm, UV).rgb;
	ALBEDO = c.rgb;
	ROUGHNESS = mr.g;
	METALLIC = mr.b;
	NORMAL_MAP = texture(tex_normal, UV).rgb;
}
