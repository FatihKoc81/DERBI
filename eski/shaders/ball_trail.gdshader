shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Topun hareket bulanıklığı: baş topta, uç hızın tersinde; ekrana dik genişler, uca doğru incelip saydamlaşır.
uniform vec3 tail = vec3(0.0);
uniform float rad = 0.12;
uniform float alpha = 0.4;
varying vec2 q;
void vertex() {
	q = UV;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 p = o + tail * UV.y;
	vec3 eye = normalize(CAMERA_POSITION_WORLD - p);
	vec3 side = normalize(cross(normalize(tail + vec3(0.0, 1e-5, 0.0)), eye));
	p += side * (UV.x - 0.5) * 2.0 * rad * mix(1.0, 0.45, UV.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float e = 1.0 - abs(q.x - 0.5) * 2.0;
	ALBEDO = vec3(0.93, 0.95, 0.97);
	ALPHA = alpha * smoothstep(0.0, 0.55, e) * pow(1.0 - q.y, 1.4);
}
