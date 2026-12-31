shader_type spatial;
render_mode cull_back, unshaded, shadows_disabled;
// Seyirci kartı (0.55 x 1.15 m dörtgen, sahaya bakar): baş, gövde, kollar silüeti; tezahürat, zıplama ve Meksika dalgası.
// INSTANCE_CUSTOM: x ten, y rastgele evre, z tür (0 normal, ~0.5 atkı, ~1 bayrak sallar), w taraf (0 ev, 1 deplasman).
uniform float excite = 0.2;
uniform float wave = -10.0;             // dalga açısı (radyan); < -5 kapalı
uniform float side_boost = 0.0;         // >0 ev sahibi coşar, <0 deplasman coşar
uniform vec3 skin0 : source_color = vec3(0.93, 0.76, 0.62);
uniform vec3 skin1 : source_color = vec3(0.4, 0.27, 0.18);
uniform float light_k = 1.0;
varying vec3 tint;
varying vec3 skin;
varying float arms;
varying float rnd;
varying float sirt;                      // tür > 1.5: arkadan görülür (yüz yerine saç)
varying vec3 gol;
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
	skin = mix(skin0, skin1, c.x);
	rnd = c.y;
	sirt = step(1.5, c.z);
	float ph = c.y * 6.2831853;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float rig = 0.5 + 0.5 * cos(o.x * 0.32 + o.z * 0.24);
	float shade = 1.0 - 0.19 * smoothstep(3.0, 7.0, o.y) + 0.11 * smoothstep(8.0, 10.0, o.y);
	gol = vec3(light_k * mix(0.98, 0.62, smoothstep(2.0, 16.0, o.y)) * shade * (0.87 + 0.15 * rig));
	float ang = atan(o.z, o.x);
	float w = 0.0;
	if (wave > -5.0) {
		float da = mod(ang - wave + 3.14159265, 6.2831853) - 3.14159265;
		w = exp(-da * da * 22.0);
	}
	float team = c.w > 0.5 ? -1.0 : 1.0;
	float ex = clamp(excite + side_boost * team * 0.6, 0.0, 1.0);
	float party = smoothstep(0.5, 0.95, ex);
	float active = step(0.5 - ex * 0.45, fract(c.y * 7.31));
	float hop = max(0.0, sin(TIME * (5.0 + c.y * 3.0) + ph)) * party * active;
	VERTEX.y += hop * 0.24 + w * 0.42;
	VERTEX.x += sin(TIME * (1.1 + c.y) + ph) * (0.038 + 0.052 * ex);
	VERTEX.y += sin(TIME * (1.8 + c.y) + ph) * 0.016;
	arms = clamp(max(party * active, w) + step(0.985, c.y) * 0.6, 0.0, 1.0);
}

void fragment() {
	// 3.33: kişi, hazır atlastan (tek doku okuması); eskiden silüet piksel piksel hesaplanıyordu
	float k = floor(fract(rnd * 13.0) * 8.0);
	float yon = fract(rnd * 5.7) > 0.5 ? UV.x : 1.0 - UV.x;
	vec4 t = texture(atlas, vec2((k + clamp(yon, 0.02, 0.98)) / 8.0, (UV.y * 0.98 + 0.01 + (arms > 0.5 ? 1.0 : 0.0)) * 0.5));
	if (t.a < 0.45) discard;
	float r2 = fract(rnd * 31.7);
	vec3 base = mix(vec3(dot(tint, vec3(0.33))), tint, 0.78) * (0.8 + 0.28 * r2);
	vec3 hair = r2 < 0.55 ? vec3(0.06, 0.045, 0.035) : (r2 < 0.85 ? vec3(0.22, 0.14, 0.08) : vec3(0.55, 0.42, 0.24));
	vec3 col = base * t.g + (sirt > 0.5 ? hair : skin) * t.b + hair * clamp(1.0 - t.g - t.b, 0.0, 1.0);
	if (!OUTPUT_IS_SRGB) col = mix(col, col * col * 1.25, 0.55);        // telefonda (doğrusal renk) kalabalık solgun durmasın
	// Omuz ve baş daha aydınlık, alt yarı ön sıradaki seyircinin gölgesinde.
	float depth = 1.0 - 0.31 * smoothstep(0.27, 0.98, UV.y);
	ALBEDO = col * t.r * gol * depth + (OUTPUT_IS_SRGB ? vec3(0.012,0.017,0.029) : vec3(0.001,0.0015,0.003));
}
