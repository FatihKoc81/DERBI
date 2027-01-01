shader_type spatial;
render_mode unshaded, shadows_disabled;
// Original low-poly spectator, region UV.x; instance colors/skin/phase shared with crowd cards.
uniform float excite = 0.2;
uniform float light_k = 1.0;
uniform vec3 skin0 : source_color = vec3(0.93, 0.76, 0.62);
uniform vec3 skin1 : source_color = vec3(0.4, 0.27, 0.18);
varying vec3 tint;
varying vec3 skin;
varying float rnd;
varying float shade;
varying float region;
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	rnd = c.y;
	tint = COLOR.rgb;
	skin = mix(skin0, skin1, c.x);
	region = UV.x;
	float ph = c.y * 6.2831853;
	float role = step(1.5, c.z);
	float launch = smoothstep(0.5, 0.95, excite) * step(0.55, fract(c.y * 7.31)) * (1.0-role);
	float lean = sin(TIME * (1.15 + c.y) + ph) * 0.025;
	VERTEX.x += lean * VERTEX.y;
	VERTEX.y += max(0.0, sin(TIME * 4.8 + ph)) * 0.12 * launch;
	if (region > 1.1) {
		float side = VERTEX.x < 0.0 ? -1.0 : 1.0;
		vec2 pivot = vec2(side * 0.167, 0.72);
		vec2 a = VERTEX.xy - pivot;
		float ang = side * (0.25 + 1.72 * launch) + sin(TIME*3.2+ph)*0.09 * (1.0-role);
		VERTEX.xy = pivot + mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * a;
	}
	shade = light_k * (0.75 + 0.22 * max(0.0, dot(normalize(NORMAL), normalize(vec3(0.55,0.85,0.5))))) * (0.85 + 0.15 * VERTEX.y);
}
void fragment() {
	vec3 hair = rnd < 0.55 ? vec3(0.07, 0.05, 0.04) : vec3(0.27, 0.17, 0.09);
	vec3 cloth = mix(vec3(dot(tint,vec3(0.333))), tint, 0.84);
	vec3 col = cloth;
	if (region > 0.1 && region < 0.4) col = skin;
	else if (region > 0.4 && region < 0.65) col = hair;
	else if (region > 0.65 && region < 0.9) col = mix(vec3(0.13,0.16,0.21), tint, 0.16);
	else if (region > 0.9 && region < 1.1) col = vec3(0.10,0.09,0.08);
	else if (region > 1.4) col = skin;
	if (!OUTPUT_IS_SRGB) col = mix(col,col*col*1.25,0.55);
	ALBEDO = col * shade;
}
