shader_type spatial;
render_mode unshaded, shadows_disabled;

// Alt sıra korkuluğu, perfore paneller ve üst sıra geçidi. Birim metre.
uniform float light_gain = 1.0;
void fragment() {
	float u = UV.x;
	float v = UV.y;
	float px = max(fwidth(u), 0.002);
	float py = max(fwidth(v), 0.002);
	float joint = abs(fract(u / 2.4 + 0.5) - 0.5) * 2.4;
	float pillar = 1.0 - smoothstep(0.022, 0.04 + px, joint);
	float grate = 0.5 + 0.5 * cos(u * 38.0);
	float rib = grate * (1.0 - smoothstep(0.06, 0.18, px));
	float rail = 1.0 - smoothstep(0.02, 0.035 + py, abs(v - 0.935));
	vec3 face = mix(vec3(0.062,0.084,0.114),vec3(0.193,0.243,0.282),v);
	face *= 0.87 + 0.16 * rib;
	face = mix(face, vec3(0.33,0.36,0.39), max(rail, pillar * 0.61));
	face *= 0.45 + 0.55 * smoothstep(0.0, 0.62, v);
	ALBEDO = (OUTPUT_IS_SRGB ? face : face * face) * light_gain;
}
