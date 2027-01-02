// Paraquedas de carga do airdrop (scripts/drop_chute.gd): a parte comum do velame (drop_chute.gdshader) e das linhas
// (drop_chute_linhas.gdshader): os parâmetros do movimento e a conta do pano. O topo de cada linha passa pela MESMA conta
// (shape na bainha), então as linhas seguem o velame enchendo, respirando, murchando e deitando.
// Espaço do paraquedas: origem no ponto de encontro das linhas (1,6 m acima da caixa), y = eixo do velame (para cima).
uniform bool live = true;              // false: material do aquecimento (desenhado num quadradinho: não mexe em nada)
uniform float uOpen = 1.0;
uniform float uDown = 0.0;
uniform vec4 uGround = vec4(0.0, 1.0, 0.0, -1000.0);   // chão: normal (xyz) e altura (w) no espaço do paraquedas
uniform float uSeed = 0.0;             // fase própria de cada paraquedas
uniform float hem_r = 3.44;            // bainha nas costuras (onde as linhas prendem): raio e altura
uniform float hem_y = 4.9;
uniform float arc = 4.4;               // comprimento do gomo da bainha ao respiro

// dobras do pano no chão: altura (x) e inclinação (yz) num ponto do chão
vec3 folds(vec2 q) {
	float a1 = q.x * 2.1 + q.y * 0.7 + uSeed * 5.0;
	float a2 = q.x * 0.9 - q.y * 2.9 + 1.7;
	float a3 = q.x * 4.3 + q.y * 3.1 + uSeed * 2.0;
	float h = 0.5 + 0.3 * sin(a1) + 0.2 * sin(a2) + 0.1 * sin(a3);
	vec2 g = vec2(0.3 * 2.1, 0.3 * 0.7) * cos(a1) + vec2(0.2 * 0.9, -0.2 * 2.9) * cos(a2) + vec2(0.1 * 4.3, 0.1 * 3.1) * cos(a3);
	return vec3(h, g);
}

// p = posição de repouso; th = ângulo na volta; v = 0 bainha .. 1 respiro; lb = estufado do gomo (0 nas costuras).
// Tudo depende só de p, th, v e lb: os dois lados de uma costura (e o topo da linha dela) saem no mesmo lugar.
vec3 shape(vec3 p, float th, float v, float lb, mat4 mm, inout vec3 n, out float fl, out vec2 pl, out float hg) {
	vec2 d = vec2(cos(th), sin(th));
	float t = TIME + uSeed * 17.0;
	float hem = 1.0 - clamp(v, 0.0, 1.0);
	hem = hem * hem * hem;
	// descendo: respira (pulso no raio; a cúpula baixa um pouco quando abre mais) e uma ondinha corre na bainha
	float br = 0.013 * sin(t * 1.7) + 0.006 * sin(t * 2.9 + 1.1);
	p.xz *= 1.0 + br;
	p.y -= br * 1.6 * max(p.y - hem_y, 0.0);
	float rp = sin(th * 6.0 - t * 2.6) * 0.6 + sin(th * 4.0 + t * 1.9 + 2.0) * 0.4;
	p.y += rp * 0.07 * hem;
	p.xz += d * (rp * 0.035 * hem);
	p.xz += d * (lb * 0.02 * sin(t * 3.3 + th * 16.0) * (0.3 + hem));     // os gomos estufam e cedem de leve
	// abrindo: vela (estreita e comprida) -> cúpula; o topo enche primeiro
	float o = uOpen;
	float q = clamp(o, 0.0, 1.0);
	float ov = o - q;                                   // passou do tamanho (tranco)
	p.xz *= 1.0 + ov * 1.15;
	p.y -= ov * 1.1 * max(p.y - hem_y, 0.0);
	if (q < 1.0) {
		float k = clamp(q * 1.6 - 0.6 * (1.0 - v), 0.0, 1.0);
		k = k * k * (3.0 - 2.0 * k);
		float kr = 1.0 - (1.0 - k) * (1.0 - k);         // enche de lado antes de baixar: o bulbo fica redondo
		float ext = clamp(1.0 + o, 0.0, 1.0);           // saindo do pacote
		float L = length(vec2(hem_r, hem_y));
		float yc = mix(0.4 + v * 1.2, L * 0.97 + v * arc * 0.95, ext);
		float fa = 1.0 - q;                             // pano batendo (mais forte antes de encher)
		float rc = (0.1 + 0.24 * sin(PI * min(v * 1.15, 1.0))) * mix(0.5, 1.0, ext);
		rc *= 1.0 + 0.45 * sin(th * 3.0 + t * 17.0 + v * 6.0) * fa;
		vec3 pc = vec3(d.x * rc, yc, d.y * rc);
		pc.xz += vec2(sin(t * 5.3 + v * 2.2), cos(t * 4.4 + v * 1.8)) * 0.16 * v * fa * ext;
		// a parte que já encheu ainda está crescendo; a bainha tremula enquanto enche
		vec3 pf = p;
		pf.xz *= mix(0.7, 1.0, q);
		float fh = k * (1.0 - k) * 4.0;
		pf.y += sin(th * 7.0 + t * 23.0) * 0.16 * fh * (0.25 + hem);
		pf.xz += d * (sin(th * 5.0 - t * 19.0) * 0.14 * fh * (0.25 + hem));
		p = vec3(mix(pc.x, pf.x, kr), mix(pc.y, pf.y, k), mix(pc.z, pf.z, kr));
		n = normalize(mix(vec3(d.x, 0.0, d.y), n, k));
	}
	fl = 0.0;
	pl = vec2(0.0);
	hg = 1.0;
	if (uDown > 0.0) {
		// murchando, 1) perde a pressão (uDown 0..0,3): a cúpula achata, uns gomos amassam para dentro e a bainha
		// fecha batendo
		float a1 = smoothstep(0.0, 0.3, uDown);
		float wob = 0.5 + 0.5 * sin(th * 3.0 + uSeed * 2.0);
		p.y -= a1 * 0.9 * v * (1.0 - 0.35 * wob);
		p.xz *= 1.0 - a1 * (0.1 + 0.2 * wob * (1.0 - v));
		p.y += a1 * (1.0 - a1 * 0.5) * sin(th * 5.0 + t * 9.0) * 0.3 * hem;
		// 2) vira uma tira larga e amassada, comprida no eixo (as costuras não abrem: tudo contínuo na volta)
		float s1 = 0.5 + 0.5 * sin(th * 2.0 + uSeed * 6.0);
		float c = clamp((uDown - 0.15) * 2.0 - 0.4 * s1, 0.0, 1.0);
		c = c * c * (3.0 - 2.0 * c);
		float wr = 0.5 + 0.5 * sin(th * 3.0 + v * 4.0 + uSeed * 3.0);
		float rk = (0.9 + 1.3 * wr) * (0.55 + 0.45 * sin(PI * min(v * 1.25, 1.0)));
		float vt = smoothstep(0.72, 1.0, v);
		rk = mix(rk, 0.12, vt);                              // o respiro fecha num nó (sem buraco mostrando o céu)
		vec3 pk = vec3(d.x * rk, 0.6 + v * arc * 1.05, d.y * rk);
		pk.y += sin(th * 5.0 + v * 9.0) * 0.35 * (1.0 - 0.8 * vt);
		p = mix(p, pk, c);
		n = normalize(mix(n, normalize(vec3(d.x, 0.35, d.y)), c));
		// 3) chão: o que passa do plano deita nele e no fim tudo deita. Pano mole: rente ao chão na bainha, nas beiradas
		// e no nó do respiro; o lado de cima só um pouco acima do de baixo; dobras baixas e uma bolsa de ar baixa no meio.
		// As dobras são do chão do mundo (x, z): não dependem do tombo
		vec3 g = uGround.xyz;
		pl = (mm * vec4(p, 1.0)).xz;
		vec3 fo = folds(pl);
		float h = dot(g, p) - uGround.w;
		vec3 rd = vec3(d.x, 0.0, d.y);
		float upr = dot(rd, g);                              // +1 lado de cima .. -1 lado de baixo (do pano deitado)
		float up = max(upr, 0.0);
		float ed = smoothstep(0.0, 0.6, up);                 // longe da beirada
		float sv = smoothstep(0.0, 0.25, v) * (1.0 - 0.55 * smoothstep(0.8, 1.0, v));
		float bolsa = smoothstep(0.3, 0.5, v) * (1.0 - smoothstep(0.62, 0.85, v)) * (0.6 + 0.4 * sin(th * 2.0 + uSeed * 4.0));
		float hf = 0.02 + 0.012 * upr + sv * (0.05 * up + (0.1 * fo.x + 0.2 * bolsa) * ed);
		float lie = smoothstep(0.6, 1.0, uDown);
		float hh = max(h, hf);
		hh = mix(hh, hf + (hh - hf) * 0.03, lie);
		p += g * (hh - h);
		hg = hh;
		fl = max(lie, clamp((hf - h) * 3.0, 0.0, 1.0));
		// deitado: normal para cima, tombando nas beiradas (o pano faz a volta) e seguindo as dobras
		vec3 gd = transpose(mat3(mm)) * vec3(fo.y, 0.0, fo.z);
		gd -= g * dot(gd, g);
		vec3 nl = normalize(g + (rd - g * upr) * (0.5 * (1.0 - up) * sv) - gd * (0.25 * sv * ed));
		n = normalize(mix(n, nl, fl));
	}
	return p;
}
