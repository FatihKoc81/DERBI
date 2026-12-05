shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, unshaded;
// Kale ağı: altıgen-kare ilmek, gol olunca topun çarptığı yerde esneyip titreyen şişkinlik.
uniform float cell = 0.16;
uniform vec4 tint : source_color = vec4(0.92, 0.94, 0.97, 0.75);
uniform vec3 hit_pos = vec3(0.0, -50.0, 0.0);
uniform float hit_amp = 0.0;
uniform float side = 1.0;
varying vec3 wp;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 d = w - hit_pos;
	float f = exp(-dot(d, d) * 0.9) * hit_amp;
	VERTEX.x += side * f;
	wp = w;
}
void fragment() {
	vec3 q = wp / cell;
	q.y += step(0.5, fract(q.x * 0.5)) * 0.5;
	vec3 f = abs(fract(q) - 0.5);
	vec3 fw = fwidth(q);
	vec3 w = fw * 0.9 + 0.03;
	vec3 use = step(vec3(1e-4), fw);
	vec3 l = (1.0 - smoothstep(0.5 - w, vec3(0.5), f)) * use;
	float a = max(max(l.x, l.y), l.z);
	if (a < 0.1) discard;
	float far_k = clamp(max(max(fw.x, fw.y), fw.z) * 2.5, 0.0, 0.6);
	ALBEDO = tint.rgb * 0.82;
	ALPHA = a * tint.a * (1.0 - far_k);
}
