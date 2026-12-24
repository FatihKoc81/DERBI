shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
// Islak saha: koyu çim, ışıkta parlayan ıslak bölgeler, birikintilerde yağmur halkaları
#include "res://shaders/pitch_common.gdshaderinc"
void fragment() {
	float L; vec4 na; vec4 nb;
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 col = cim_rengi(wp.xz, vw, L, na, nb);
	float su = smoothstep(0.50, 0.66, na.g * 0.6 + na.r * 0.4) * wet;
	col *= 1.0 - wet * 0.2 - su * 0.18;
	vec2 g = (nb.bg - 0.5) * mix(0.22, 0.06, su);
	float yakin = 1.0 - smoothstep(12.0, 38.0, -VERTEX.z);
	if (su > 0.05 && yakin > 0.0) {
		// yağmur halkaları: her hücrede bir damla
		vec2 c = wp.xz * 2.6; vec2 ci = floor(c); vec2 cf = fract(c) - 0.5;
		float h = fract(sin(dot(ci, vec2(12.99, 78.23))) * 43758.5);
		float t = fract(TIME * 0.9 + h); float r = length(cf);
		g += cf / max(r, 0.02) * sin((r - t * 0.45) * 60.0) * exp(-abs(r - t * 0.45) * 26.0) * (1.0 - t) * 0.35 * su * yakin;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(g.x, 1.0, g.y, 0.0)).xyz);
	ALBEDO = col * roof_tint(roof_shadow(wp));
	ROUGHNESS = mix(0.62, 0.22, su) - L * 0.05;
	SPECULAR = mix(0.3, 0.65, su) * wet;
}
