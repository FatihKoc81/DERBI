shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, unshaded;
uniform float cell = 0.2;
uniform vec4 tint : source_color = vec4(0.95, 0.97, 1.0, 0.85);
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec3 q = wp / cell;
	vec3 f = abs(fract(q) - 0.5);
	vec3 fw = fwidth(q);
	vec3 w = fw * 1.2 + 0.04;
	vec3 use = step(vec3(1e-4), fw);
	vec3 l = (1.0 - smoothstep(0.5 - w, vec3(0.5), f)) * use;
	float a = max(max(l.x, l.y), l.z);
	if (a < 0.08) discard;
	ALBEDO = tint.rgb;
	ALPHA = a * tint.a;
}
