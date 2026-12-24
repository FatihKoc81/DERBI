shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
// 3.31 kısa saç: kafa derisinden katman katman yükselen teller (kürk yöntemi). Kask gibi duran tek parça saç yerine
// ensede ve şakakta tenle karışan, tepede uzayan saç. Uzak görünümde tek katman (layers = 1).
#define OWN_VERTEX
#include "res://shaders/player_common.gdshaderinc"
uniform sampler2D strand_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 cut = vec4(0.014, 0.004, 0.35, 0.0);   // tepe boyu, yan boyu (m), yatıklık, kıvırcıklık
uniform float layers = 7.0;
varying float lay;
varying float edge;
varying float hgt;

void vertex() {
	lay = COLOR.g;
	edge = COLOR.b;
	rp = CUSTOM0.xyz;
	float tuft = mix(0.72, 1.18, textureLod(strand_tex, UV * 7.0, 0.0).b);
	hgt = mix(cut.y, cut.x, CUSTOM0.w) * mix(0.25, 1.0, edge) * tuft;
	VERTEX += NORMAL * (hgt * (layers > 1.5 ? lay : 0.8) + 0.0006);
}

void fragment() {
	vec2 dir = normalize(UV + vec2(0.0, 1e-4));
	vec2 u = UV - dir * lay * hgt * cut.z * 2.2;
	vec3 s = texture(strand_tex, u * mix(vec2(30.0), vec2(17.0), cut.w)).rgb;
	float keep = s.r;
	if (layers > 1.5) {
		if (keep < lay * 0.86 - 0.1 + (1.0 - edge) * 0.55) discard;
	} else if (edge < 0.12) discard;
	float depth = layers > 1.5 ? lay : 0.75;
	vec3 col = hair_c * mix(0.75, 1.35, s.g) * mix(0.42, 1.12, depth);
	col += hair_c * 0.35 * pow(s.g, 4.0) * depth;
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	col *= roof_tint_p(roof_shadow(wpos));
	ALBEDO = col;
	ROUGHNESS = mix(0.62, 0.35, wet);
	SPECULAR = 0.3;
	RIM = 0.12 + glow * 0.5;
	RIM_TINT = 0.6;
	EMISSION = col * glow * 0.18;
}
