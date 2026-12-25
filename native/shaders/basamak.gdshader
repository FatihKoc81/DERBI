shader_type spatial;
render_mode unshaded, shadows_disabled;
// Tribün basamak yüzeyleri ve merdivenler (3.34): kalabalığın arası koyu, merdivenler açık renk
uniform vec3 zemin : source_color = vec3(0.07, 0.08, 0.11);
uniform vec3 merdiven : source_color = vec3(0.42, 0.52, 0.62);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float m = 0.0;
	if (abs(wp.z) > 40.0 && abs(wp.x) < 60.0) m = 1.0 - step(0.75, abs(fract((wp.x + 12.0) / 24.0) - 0.5) * 24.0);
	else if (abs(wp.x) > 60.0 && abs(wp.z) < 33.0) m = 1.0 - step(0.75, abs(fract((wp.z + 13.0) / 26.0) - 0.5) * 26.0);
	ALBEDO = mix(zemin, merdiven, m);
}
