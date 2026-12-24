shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Islak zemin sıçraması (scripts/islak.gd): bütün damlalar tek çizim. COLOR.rgb = hız (m/s), INSTANCE_CUSTOM = (doğuş anı, ömür, boy, tür).
// tür: 0 damla, 1 yerde büyüyen halka, 2 su buğusu, 3 ıslak iz
uniform float simdi = 0.0;
uniform vec3 renk : source_color = vec3(0.86, 0.9, 0.95);
varying vec2 q;
varying float k;
varying float tur;
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	vec3 v = COLOR.rgb;
	float t = simdi - c.x;
	k = t / max(c.y, 0.001);
	tur = c.w;
	q = VERTEX.xy * 2.0;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 p;
	if (k < 0.0 || k >= 1.0) {
		p = vec3(0.0, -5.0, 0.0);
	} else if (tur < 0.5) {
		vec3 m = o + v * t + vec3(0.0, -4.9 * t * t, 0.0);
		vec3 w = v + vec3(0.0, -9.8 * t, 0.0);
		vec3 eye = normalize(CAMERA_POSITION_WORLD - m);
		float s = max(length(w), 0.01);
		vec3 side = normalize(cross(w / s, eye) + vec3(1e-4));
		p = m + side * VERTEX.x * c.z + (w / s) * VERTEX.y * (c.z + s * 0.022);
		if (m.y < 0.005) p = vec3(0.0, -5.0, 0.0);
	} else if (tur < 1.5) {
		p = o + vec3(VERTEX.x, 0.0, VERTEX.y) * c.z * mix(0.25, 1.0, sqrt(k));
	} else if (tur < 2.5) {
		vec3 m = o + v * t * (1.0 - 0.45 * k);
		vec3 r = vec3(VIEW_MATRIX[0][0], VIEW_MATRIX[1][0], VIEW_MATRIX[2][0]);
		vec3 u = vec3(VIEW_MATRIX[0][1], VIEW_MATRIX[1][1], VIEW_MATRIX[2][1]);
		p = m + (r * VERTEX.x + u * VERTEX.y) * c.z * mix(0.5, 1.6, k);
		p.y = max(p.y, 0.01);
	} else {
		vec3 d = normalize(vec3(v.x, 0.0, v.z) + vec3(1e-4, 0.0, 0.0));
		p = o + d * VERTEX.y * c.z * 1.5 + vec3(-d.z, 0.0, d.x) * VERTEX.x * c.z;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float d = length(q);
	float a;
	if (tur < 0.5) a = (1.0 - smoothstep(0.35, 1.0, d)) * 0.8 * (1.0 - k * k);
	else if (tur < 1.5) a = smoothstep(0.55, 0.8, d) * (1.0 - smoothstep(0.85, 1.0, d)) * 0.4 * (1.0 - k);
	else if (tur < 2.5) a = (1.0 - smoothstep(0.0, 1.0, d)) * 0.26 * (1.0 - k) * (1.0 - k);
	else a = (1.0 - smoothstep(0.35, 1.0, d)) * 0.13 * (1.0 - k);
	ALBEDO = renk;
	ALPHA = a;
}
