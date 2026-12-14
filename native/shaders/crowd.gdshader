shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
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
varying float scarf;
varying float rnd;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
	skin = mix(skin0, skin1, c.x);
	rnd = c.y;
	float ph = c.y * 6.2831853;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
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
	VERTEX.x += sin(TIME * (1.3 + c.y) + ph) * 0.025;
	arms = clamp(max(party * active, w) + step(0.985, c.y) * 0.6, 0.0, 1.0);
	scarf = step(0.35, c.z) * step(c.z, 0.7);
}

float sd_rbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 m = vec2((UV.x - 0.5) * 0.55, (1.0 - UV.y) * 1.15);
	float sway = sin(TIME * 3.0 + rnd * 20.0) * 0.02 * arms;
	float head = length(m - vec2(sway * 0.5, 0.93)) - 0.1;
	float body = sd_rbox(m - vec2(0.0, 0.4), vec2(0.165 - (0.62 - m.y) * 0.05, 0.36), 0.07);
	float d = min(head, body);
	float arm = 10.0;
	if (arms > 0.5) {
		vec2 a1 = m - vec2(0.19 + sway, 0.9);
		vec2 a2 = m - vec2(-0.19 + sway, 0.9);
		arm = min(sd_rbox(a1, vec2(0.04, 0.2), 0.03), sd_rbox(a2, vec2(0.04, 0.2), 0.03));
		d = min(d, arm);
	}
	if (d > 0.0) discard;
	vec3 col = mix(vec3(dot(tint, vec3(0.33))), tint, 0.72) * (0.78 + 0.3 * fract(rnd * 31.7));
	if (head < 0.0) {
		col = skin;
		col = mix(col, tint * 0.25 + vec3(0.04), step(0.97, m.y) * step(0.5, fract(rnd * 13.0)));
	} else if (arm < 0.0 && body >= 0.0) {
		col = m.y > 1.05 ? skin : tint;
	}
	if (scarf > 0.5 && body < 0.0 && abs(m.y - 0.66) < 0.035) {
		col = vec3(1.0) - tint * 0.6;
	}
	ALBEDO = col * (0.82 + 0.18 * m.y) * light_k;
	ROUGHNESS = 0.95;
}
