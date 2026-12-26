// Águia com esqueleto (assets/pet/aguia_rig.glb): os ossos já dobram a malha; aqui só a pele (cor, rugosidade e relevo).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;

void fragment() {
	vec4 c = texture(tex_albedo, UV);
	vec3 mr = texture(tex_orm, UV).rgb;
	ALBEDO = c.rgb;
	// a malha é fechada: o avesso só aparece por dobras e frestas -> sem brilho
	// penas foscas (sem brilho de óleo/fritura): a rugosidade vem do ORM (penas 0,95; bico e pés 0,55; garras 0,45),
	// sem metal e com reflexo especular baixo
	ROUGHNESS = FRONT_FACING ? mr.g : 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.25;
	// relevo feito aqui (a mesma conta do NORMAL_MAP do Godot) para acertar a normal final: a malha tem dobras (tiras
	// com a ordem dos vértices invertida) e avesso, e o Godot vira a normal do avesso para longe da câmera; uma normal
	// assim pega a luz de TRÁS (o sol atrás da águia) e a tira fica clara e chapada (manchas bege nas asas erguidas,
	// tracinhos claros entre as penas no voo, frestas claras na pousada). Normal espelhada para o lado da câmera: o
	// avesso e as dobras ficam iguais à pele em volta. E nunca rasante (no máximo ~60° da câmera): cada pena é uma
	// casca fina fechada com normais suaves, e na borda de cada uma a normal passa por "de lado" para a câmera; ali o
	// sol de trás do saguão acendia uma faixa de 1-2 px (os tracinhos bege pontilhados ao longo das bordas das penas).
	vec2 nxy = texture(tex_normal, UV).xy * 2.0 - 1.0;
	vec3 n = normalize(TANGENT * nxy.x + BINORMAL * nxy.y + NORMAL * sqrt(max(0.0, 1.0 - dot(nxy, nxy))));
	float nv = dot(n, VIEW);
	n = normalize(n - nv * VIEW + VIEW * max(abs(nv), 0.5));
	NORMAL = n;
}
