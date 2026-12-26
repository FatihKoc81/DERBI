shader_type spatial;
render_mode cull_disabled;
// 3.32 saç: kafa derisinden büyütülen tutam kartları (kabuk = 0) ve kısa saç kabuğu (kabuk = katman sayısı).
// Parlama tel yönüne göre iki şerit (Kajiya-Kay): biri ışık renginde, biri saç renginde.
#define OWN_VERTEX
#include "res://shaders/player_common.gdshaderinc"
uniform sampler2D tutam_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D strand_tex : filter_linear_mipmap, repeat_enable;
uniform float kabuk = 0.0;
uniform float solma = 0.0;                        // yanlarda tenle karışarak kısalma
uniform vec4 cut = vec4(0.010, 0.0025, 0.4, 0.0);   // kabuk: tepe boyu, yan boyu (m), yatıklık, kıvırcıklık
varying float t;
varying float rnd;
varying float sik;
varying vec3 tel;
varying float kay;

void vertex() {
	t = COLOR.g;
	rnd = COLOR.b;
	sik = COLOR.a;
	if (kabuk > 0.5) { rnd *= mix(1.0, smoothstep(0.12, 0.72, sik), solma); sik = smoothstep(0.62, 1.0, sik); }
	rp = CUSTOM0.xyz;
	if (kabuk > 0.5) {
		float tuft = mix(0.75, 1.2, textureLod(strand_tex, UV * 9.0, 0.0).b);
		VERTEX += NORMAL * (mix(cut.y, cut.x, sik) * mix(0.3, 1.0, rnd) * tuft * (kabuk > 1.5 ? t : 0.7) + 0.0004);
	}
}

void fragment() {
	vec3 col;
	float isik;
	if (kabuk > 0.5) {
		vec2 dir = normalize(UV - vec2(0.5, 0.42) + vec2(1e-4));
		vec2 u = UV - dir * t * mix(cut.y, cut.x, sik) * cut.z * 2.5;
		vec3 s = texture(strand_tex, mix(u, u + sin(u.yx * 900.0) * 0.0012, cut.w) * mix(26.0, 15.0, cut.w)).rgb;
		if (kabuk > 1.5) {
			if (s.r < t * 0.80 + (1.0 - rnd) * 0.75 - 0.08) discard;
		} else if (rnd < 0.25) discard;
		isik = s.g;
		kay = s.b;
		col = hair_c * mix(0.6, 1.3, s.g) * mix(0.45, 1.05, kabuk > 1.5 ? t : 0.8);
	} else {
		vec3 s = texture(tutam_tex, UV).rgb;
		float esik = mix(0.30, 0.20, smoothstep(0.0006, 0.004, fwidth(VERTEX.y)));
		if (s.r < esik) discard;
		isik = s.g;
		kay = s.b;
		// kökte koyu, uçta açık; tutamdan tutama ton farkı
		col = hair_c * mix(0.62, 1.32, s.g) * mix(0.50, 1.12, smoothstep(0.0, 0.7, t)) * mix(0.86, 1.14, rnd);
	}
	tel = normalize(TANGENT);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	col *= roof_tint_p(roof_shadow(wpos));
	ALBEDO = col;
	ROUGHNESS = 0.7;
	SPECULAR = 0.025;
	AO = mix(0.55, 1.0, kabuk > 0.5 ? 0.6 + 0.4 * t : t);
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = col * glow * 0.18;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float dif = clamp((ndl + 0.25) / 1.25, 0.0, 1.0);
	DIFFUSE_LIGHT += dif * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(VIEW + LIGHT);
	float s = (kay - 0.5) * 0.35;
	vec3 t1 = normalize(tel + NORMAL * (s - 0.10));
	vec3 t2 = normalize(tel + NORMAL * (s + 0.16));
	float d1 = dot(t1, h);
	float d2 = dot(t2, h);
	float p1 = pow(sqrt(max(1.0 - d1 * d1, 0.0)), mix(70.0, 120.0, wet));
	float p2 = pow(sqrt(max(1.0 - d2 * d2, 0.0)), 26.0);
	float g = smoothstep(-0.1, 0.35, ndl) * ATTENUATION;
	SPECULAR_LIGHT += (vec3(0.0022) * p1 * mix(1.0, 1.8, wet) + hair_c * 0.24 * p2) * g * LIGHT_COLOR;
}
