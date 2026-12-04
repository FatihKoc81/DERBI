shader_type spatial;
render_mode unshaded;
// LED reklam panosu: kayan renk dalgaları.
uniform vec4 c1 : source_color = vec4(0.05, 0.3, 0.9, 1.0);
uniform vec4 c2 : source_color = vec4(0.9, 0.1, 0.2, 1.0);
uniform float speed = 0.25;
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	float u = (wp.x + wp.z) * 0.05 + TIME * speed;
	float band = smoothstep(0.35, 0.65, fract(u));
	vec3 col = mix(c1.rgb, c2.rgb, band);
	col *= 0.75 + 0.25 * step(0.5, fract(wp.y * 6.0 + u * 8.0));
	ALBEDO = col * 1.6;
}
