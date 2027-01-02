// Paraquedas de carga do airdrop (scripts/drop_chute.gd): as linhas, as fitas e o pacote guardado (uma malha só). A
// conta do pano é a do drop_chute.gdshaderinc (a mesma do velame): o topo de cada linha passa por ela na bainha.
//  - linhas de suspensão (16, uma por costura): cordas cáqui do ponto de encontro (uConf) até a bainha, viradas para a
//    câmera com normal de corda redonda. Frouxas quando o velame murcha e, no chão, deitadas nele em curvas leves;
//  - fitas (4, uma por manilha; uRis = manilhas, uma coluna cada): nylon oliva chato de 3,5 cm, com listras finas no
//    comprimento e a beira mais escura. 9 pontos; retas no ar; no pouso passam pelos pontos que o script manda (uP1..uP7;
//    w = 2 x superfície + quanto já deitou; superfície 0 chão, 1 parede do lado curto, 2 beirada, 3 topo da caixa);
//  - guardado (uPack = 1): o pacote de lona em cima da caixa e as 4 fitas curtas até ele.
// Nunca mais finas que ~1,5 pixel na tela (de longe, a fitinha deitada vista de raspão vira de frente para a câmera):
// sem tracejado cintilando. Recebe sombra (da caixa, do velame); não faz (a malha das linhas tem a sombra desligada).
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

#include "res://assets/vehicles/drop_chute.gdshaderinc"

uniform float uLineW = 1.0;            // largura (afina no fim, afundando)
uniform mat4 uRis = mat4(1.0);         // manilhas da caixa no espaço do paraquedas (colunas 0..3)
uniform mat4 uP1 = mat4(1.0);          // pouso: pontos 1..7 de cada fita (do encontro para a manilha)
uniform mat4 uP2 = mat4(1.0);
uniform mat4 uP3 = mat4(1.0);
uniform mat4 uP4 = mat4(1.0);
uniform mat4 uP5 = mat4(1.0);
uniform mat4 uP6 = mat4(1.0);
uniform mat4 uP7 = mat4(1.0);
uniform vec4 uConf = vec4(0.0);        // ponto de encontro (xyz); w >= 1: as fitas seguem uP1..uP5 (w - 1 = no chão)
uniform vec4 uWall = vec4(1.0, 0.0, 0.0, 0.0);   // pouso: normal (para fora) do lado curto por onde as fitas descem
uniform float uPack = 0.0;             // 1: guardado (pacote e fitas curtas; sem linhas de suspensão)
uniform float uPx = 0.0014;            // 1 / altura da tela 3D (em pixels): largura mínima
uniform vec3 col_web : source_color = vec3(0.4, 0.39, 0.25);     // fita de nylon oliva-cáqui
uniform vec3 col_cord : source_color = vec3(0.49, 0.46, 0.36);   // corda cáqui
uniform vec3 col_pack : source_color = vec3(0.12, 0.155, 0.22);  // lona do pacote (o azul do velame)

varying vec3 vInfo;      // linhas: (0..1 no comprimento, -1..1 de uma beira à outra, 0,5 corda / 1 fita);
                         // pacote: (x, z do pacote, 2 + y)

// a caixa no espaço do paraquedas, tirada das 4 manilhas: meio do topo (o) e os eixos x, y, z dela
void caixa(out vec3 o, out vec3 ax, out vec3 ay, out vec3 az) {
	vec3 s0 = uRis[0].xyz;
	vec3 s1 = uRis[1].xyz;
	vec3 s2 = uRis[2].xyz;
	vec3 s3 = uRis[3].xyz;
	o = (s0 + s1 + s2 + s3) * 0.25;
	ax = (s0 - s1 + s3 - s2) / 2.4;
	az = (s0 - s3 + s1 - s2) / 1.8;
	ay = normalize(cross(az, ax));
}

void vertex() {
	vInfo = vec3(UV, 0.5);
	if (live) {
		if (UV2.y > 0.5) {
			// o pacote (guardado): caixa de lona no meio da tampa, posta na moldura das manilhas; aberto, some
			vec3 pv = VERTEX;
			vec3 o;
			vec3 ax;
			vec3 ay;
			vec3 az;
			caixa(o, ax, ay, az);
			VERTEX = uPack > 0.5 ? o + ax * pv.x + ay * pv.y + az * pv.z : vec3(0.0);
			NORMAL = normalize(ax * NORMAL.x + ay * NORMAL.y + az * NORMAL.z);
			vInfo = vec3(pv.x, pv.z, 2.0 + pv.y);
		} else {
			// fitinha: UV = (0 no encontro .. 1 na ponta, lado -1/+1); UV2.x = volta da costura; COLOR = manilha (um 1)
			float s = UV.x;
			float ris = dot(COLOR, vec4(1.0));
			vec3 cf = uConf.xyz;
			vec3 g = uGround.xyz;
			vec3 p;
			vec3 dir;
			float w;
			float lf = 0.0;          // 0 no ar (virada para a câmera) .. 1 deitada chata na superfície
			vec3 ns = g;             // a superfície onde deita
			bool hide = false;
			if (ris > 0.5) {
				// fita: 9 pontos do encontro (0) à manilha (8)
				vec3 o;
				vec3 ax;
				vec3 ay;
				vec3 az;
				caixa(o, ax, ay, az);
				vec3 rS = (uRis * COLOR).xyz;
				if (uPack > 0.5) {
					cf = o + (rS - o) * 0.3 + ay * 0.15;       // guardada: até o canto de cima do pacote
				}
				vec4 q[9];
				for (int i = 0; i < 9; i++) {
					q[i] = vec4(mix(cf, rS, float(i) / 8.0), 0.0);
				}
				if (uConf.w > 0.5) {
					q[0].w = uConf.w - 1.0;
					q[1] = uP1 * COLOR;
					q[2] = uP2 * COLOR;
					q[3] = uP3 * COLOR;
					q[4] = uP4 * COLOR;
					q[5] = uP5 * COLOR;
					q[6] = uP6 * COLOR;
					q[7] = uP7 * COLOR;
					q[8].w = q[7].w;
				}
				int k = clamp(int(s * 8.0 + 0.5), 0, 8);
				vec4 cur = q[k];
				p = cur.xyz;
				dir = q[min(k + 1, 8)].xyz - q[max(k - 1, 0)].xyz;
				if (dot(dir, dir) < 1e-8) {
					dir = rS - cf;
				}
				// onde deita: chão, parede do lado curto, beirada (entre as duas) e topo da caixa
				float sup = floor(cur.w * 0.5 + 0.001);
				lf = clamp(cur.w - 2.0 * sup, 0.0, 1.0);
				vec3 wn = uWall.xyz;
				ns = sup < 0.5 ? g : (sup < 1.5 ? wn : (sup < 2.5 ? normalize(ay + wn) : ay));
				w = 0.035;
				vInfo.z = 1.0;
			} else {
				hide = uPack > 0.5;
				float th = UV2.x * TAU;
				vec3 hn = vec3(0.0, 1.0, 0.0);
				float f0;
				vec2 p0;
				float h0;
				vec3 b = shape(vec3(cos(th) * hem_r, hem_y, sin(th) * hem_r), th, 0.0, 0.0, MODEL_MATRIX, hn, f0, p0, h0);
				p = mix(cf, b, s);
				dir = b - cf;
				// frouxa quando o velame murcha: barriga para baixo; no chão, curvas leves de lado (a folga)
				p -= g * (s * (1.0 - s) * 1.6 * clamp(uDown * 6.0, 0.0, 1.0));
				float lie = smoothstep(0.7, 1.0, uDown);
				vec3 pr = cross(g, dir);
				pr = pr / max(length(pr), 1e-5);
				float a1 = 0.16 * sin(th * 3.7 + uSeed * 2.3) * lie;
				float a2 = 0.05 * cos(th * 5.1 + uSeed) * lie;
				p += pr * (sin(PI * s) * a1 + sin(TAU * s) * a2);
				dir += pr * (PI * cos(PI * s) * a1 + TAU * cos(TAU * s) * a2);
				lf = 1.0 - clamp((dot(g, p) - uGround.w) / 0.08, 0.0, 1.0);
				w = 0.018;
				vInfo.z = 0.5;
			}
			mat4 im = inverse(MODEL_MATRIX);
			vec3 cam = (im * vec4(INV_VIEW_MATRIX[3].xyz, 1.0)).xyz;
			vec3 tv = cam - p;
			float dist = max(length(tv), 1e-4);
			vec3 dn = normalize(dir);
			vec3 sdc = cross(dn, tv);
			sdc = sdc / max(length(sdc), 1e-5);
			vec3 sdf = cross(dn, ns);
			sdf = sdf / max(length(sdf), 1e-5);
			if (dot(sdf, sdc) < 0.0) {
				sdf = -sdf;
			}
			// nunca mais fina que ~1,5 pixel (senão vira tracejado que cintila andando). Deitada e vista de raspão a largura
			// some: só fica chata se ainda der uns 2 pixels; senão vira de frente para a câmera (a luz continua a de deitada)
			float pxw = dist * 2.0 * uPx / max(abs(PROJECTION_MATRIX[1][1]), 0.1);     // 1 pixel aqui (m); em textura o y vem trocado
			float vs = dot(sdf, tv) / dist;
			float lg = lf * smoothstep(1.3, 2.3, w * sqrt(max(1.0 - vs * vs, 0.0)) / pxw);
			w = max(w, 1.5 * pxw) * uLineW;
			// no chão: por cima dele (deitada chata a ~1,2 cm; de pé, virada para a câmera, meia largura acima)
			float hp = dot(g, p) - uGround.w;
			p += g * max(0.012 + 0.5 * w * (1.0 - lg) - hp, 0.0);
			vec3 sd = normalize(mix(sdc, sdf, lg) + sdc * 1e-3);
			p += sd * (UV.y * 0.5 * w);
			VERTEX = hide ? vec3(0.0) : p;
			// normal: de corda redonda (virada para a câmera, dobra para as beiradas); deitada, a da superfície
			vec3 vp = tv - dn * dot(tv, dn);
			vp = vp / max(length(vp), 1e-5);
			vec3 nc = normalize(vp + sdc * (UV.y * 0.9));
			NORMAL = normalize(mix(nc, ns, lf));
			vInfo.xy = vec2(s, UV.y);
		}
	}
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;        // fitinha dos dois lados: vale sempre a normal do vértice
	}
	ROUGHNESS = 0.8;
	if (vInfo.z > 1.5) {
		// pacote: lona no azul do velame, com duas fitas cruzadas, e mais escuro junto da tampa
		vec2 q = vInfo.xy;
		float aa = fwidth(q.x) + fwidth(q.y);
		float st = 1.0 - smoothstep(0.02, 0.02 + aa, min(abs(q.x), abs(q.y)));
		vec3 c = mix(col_pack * 1.15, col_web, st);
		c *= mix(0.65, 1.0, smoothstep(-0.045, 0.04, vInfo.z - 2.0));
		ALBEDO = c;
	} else {
		float a = vInfo.y;                                   // -1..1 de uma beira à outra
		float det = 1.0 - smoothstep(0.25, 0.7, fwidth(a));  // fitinha com poucos pixels (longe): sem detalhe
		if (vInfo.z > 0.75) {
			// fita de nylon: listras finas no comprimento e a beira mais escura (a costura da borda)
			vec3 c = col_web * (1.0 - 0.16 * det * (0.5 + 0.5 * sin(a * PI * 5.5)));
			ALBEDO = c * mix(1.0, 0.6, smoothstep(0.62, 0.95, abs(a)) * det);
		} else {
			ALBEDO = col_cord * mix(1.0, 0.78, smoothstep(0.45, 1.0, abs(a)) * det);
		}
	}
}
