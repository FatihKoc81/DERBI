shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, blend_mix;
// 3.36 menü sahnesi: çimin üstünde turkuaz sis; oyuncuların ayağında yumuşak temas gölgesi.
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p){ vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment(){
	vec2 p = (UV - 0.5) * vec2(16.0, 13.0);
	float du = n(p * vec2(0.7, 0.9) + vec2(TIME * 0.05, 0.0)) * 0.6 + n(p * vec2(1.7, 2.1) - vec2(TIME * 0.04, 0.0)) * 0.4;
	float yakin = smoothstep(-5.5, 4.5, p.y);
	vec3 col = mix(vec3(0.07, 0.46, 0.5), vec3(0.01, 0.05, 0.13), yakin);
	col += vec3(0.05, 0.25, 0.27) * du * (1.0 - yakin * 0.7);
	col += vec3(0.25, 0.5, 0.55) * exp(-dot(p * vec2(0.4, 0.3), p * vec2(0.4, 0.3))) * 0.35;
	float g = 0.0;
	for (int i = 0; i < 2; i++){
		vec2 q = p - vec2(i == 0 ? -1.62 : 1.62, 1.3);
		g = max(g, exp(-dot(q * vec2(2.6, 4.5), q * vec2(2.6, 4.5))));
	}
	col *= 1.0 - 0.75 * g;
	if (!OUTPUT_IS_SRGB){ col = pow(col, vec3(2.1)); }
	ALBEDO = col;
	ALPHA = OUTPUT_IS_SRGB ? 0.86 : 0.93;
}
