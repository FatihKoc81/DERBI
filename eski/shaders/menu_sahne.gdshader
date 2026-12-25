shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, blend_mix;
// 3.36 menü sahnesi: karartılmış stadyum üstüne lacivert perde, ışık yayı ve çimde turkuaz sis (tek düzlem, yalnız menüde).
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p){ vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment(){
	vec2 u = vec2((UV.x - 0.5) * 16.0, (0.5 - UV.y) * 7.4);
	vec3 col = mix(vec3(0.012, 0.03, 0.11), vec3(0.03, 0.05, 0.2), smoothstep(-1.0, 2.6, u.y));
	float a = 0.87;
	// projektör yayı
	float yay = 1.62 + 0.028 * u.x * u.x;
	float s = u.x / 0.36;
	float lam = exp(-pow((fract(s) - 0.5) * 3.6, 2.0) * 3.0) * exp(-pow((u.y - yay) / 0.055, 2.0));
	lam *= 0.55 + 0.45 * h(vec2(floor(s), 3.0));
	float hale = exp(-abs(u.y - yay) * 2.1) * 0.35;
	float hz = max(0.0, yay - u.y);
	float huzme = exp(-hz * 0.75) * step(u.y, yay) * (0.5 + 0.5 * n(vec2(u.x * 1.8 / (1.0 + hz * 0.6), 1.0))) * 0.24;
	col += vec3(0.75, 0.9, 1.0) * (lam * 1.6 + hale * 0.6 + huzme);
	// zeminde sis
	float du = n(u * vec2(0.55, 1.1) + vec2(TIME * 0.05, 0.0)) * 0.6 + n(u * vec2(1.3, 2.2) - vec2(TIME * 0.04, 0.0)) * 0.4;
	float sis = smoothstep(0.9, -1.7, u.y) * (0.35 + 0.8 * du);
	col = mix(col, vec3(0.10, 0.62, 0.66), clamp(sis * 1.0, 0.0, 0.92));
	col += vec3(0.35, 0.65, 0.75) * exp(-dot(u * vec2(0.42, 0.9), u * vec2(0.42, 0.9))) * 0.3;
	// sağda kendi çapraz çizgilerimiz
	for (int i = 0; i < 2; i++){
		float x = u.x - 4.1 - float(i) * 1.35 - u.y * 0.42;
		float b = smoothstep(0.0, 0.03, x) * (1.0 - smoothstep(0.95, 0.98, x));
		col = mix(col, vec3(0.05, 0.35, 0.34) + 0.25 * smoothstep(-2.0, 2.5, u.y), b * 0.4);
	}
	if (!OUTPUT_IS_SRGB){ col = pow(col, vec3(2.1)); a = 0.955; }      // telefonda (Mobile) renkler doğrusal uzayda
	ALBEDO = col;
	ALPHA = max(a, clamp(sis, 0.0, 0.93));
}
