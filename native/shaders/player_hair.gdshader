shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
// Futbolcu saçı (kart ağı, alfa kesme).
#include "res://shaders/player_common.gdshaderinc"

void fragment() {
	vec3 col;
	float rough;
	float spec;
	float rim;
	{
		vec4 h = texture(hair_tex, UV);
		if (h.a < 0.42) discard;
		// saç teli: dokudaki tel çizgileri + uca doğru açılan ton, kökte koyu
		col = hair_c * clamp(h.r / hair_avg, 0.25, 1.9);
		col *= mix(0.6, 1.0, smoothstep(0.42, 0.8, h.a));
		rough = 0.5;
		spec = 0.35;
		rim = 0.1;
	}
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	col *= roof_tint_p(roof_shadow(wpos));
	ALBEDO = col;
	ROUGHNESS = mix(rough, rough * 0.55, wet);
	SPECULAR = spec;
	RIM = rim + glow * 0.5;
	RIM_TINT = 0.6;
	EMISSION = col * glow * 0.18;
}
