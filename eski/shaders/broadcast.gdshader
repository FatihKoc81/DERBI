shader_type canvas_item;
// Yayın görüntüsü rengi: hafif keskinleştirme, doygunluk/kontrast, sıcak ışık–soğuk gölge tonlaması, vinyet.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float vignette = 0.32;
uniform float contrast = 1.07;
uniform float sat = 0.94;
uniform float sharpen = 0.35;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen_tex, uv).rgb;
	vec3 b = (texture(screen_tex, uv + vec2(px.x, 0.0)).rgb + texture(screen_tex, uv - vec2(px.x, 0.0)).rgb
		+ texture(screen_tex, uv + vec2(0.0, px.y)).rgb + texture(screen_tex, uv - vec2(0.0, px.y)).rgb) * 0.25;
	c += (c - b) * sharpen;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	c = (c - 0.5) * contrast + 0.5;
	c += vec3(0.014, 0.007, -0.01) * smoothstep(0.5, 1.0, l) + vec3(-0.01, 0.0, 0.014) * (1.0 - smoothstep(0.0, 0.35, l));
	vec2 d = uv - 0.5;
	d.x *= 1.25;
	c *= 1.0 - vignette * smoothstep(0.42, 0.98, length(d) * 1.45);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
