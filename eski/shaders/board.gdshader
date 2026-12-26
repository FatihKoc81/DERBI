shader_type spatial;
render_mode unshaded;
// LED reklam panosu / tribün şerit ekranı: kayan dalgalar, ok desenleri; gol anında takım renginde yanıp söner.
uniform vec4 c1 : source_color = vec4(0.05, 0.3, 0.9, 1.0);
uniform vec4 c2 : source_color = vec4(0.9, 0.1, 0.2, 1.0);
uniform vec4 flash_col : source_color = vec4(1.0, 0.85, 0.1, 1.0);
uniform float speed = 0.25;
uniform float style = 0.0;
uniform float flash = 0.0;
uniform float bright = 1.6;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float u = (wp.x + wp.z) * 0.05 + TIME * speed;
	vec3 col;
	if (style < 0.5) {
		float band = smoothstep(0.35, 0.65, fract(u));
		col = mix(c1.rgb, c2.rgb, band);
	} else {
		float ch = fract((wp.x - wp.z) * 0.35 + abs(UV.y - 0.5) * 0.9 - TIME * speed * 3.0);
		col = mix(c1.rgb, c2.rgb, step(0.5, ch));
	}
	// LED ızgara dokusu
	vec2 gk = vec2(wp.x + wp.z, wp.y) * 22.0;
	vec2 g = fract(gk);
	float led = smoothstep(0.0, 0.2, g.x) * smoothstep(0.0, 0.2, g.y) * (1.0 - smoothstep(0.8, 1.0, g.x)) * (1.0 - smoothstep(0.8, 1.0, g.y));
	// 3.2: ızgara piksel boyutuna yaklaşınca ortalamaya söner (yakın/yan açıda hare deseni olmasın)
	vec2 fw = fwidth(gk);
	float fade = 1.0 - smoothstep(0.25, 0.6, max(fw.x, fw.y));
	col *= mix(0.88, 0.78 + 0.22 * led, fade);
	float fl = flash * (0.6 + 0.4 * step(0.5, fract(TIME * 4.0)));
	col = mix(col, flash_col.rgb, fl);
	ALBEDO = col * bright;
}
