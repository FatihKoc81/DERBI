shader_type spatial;
render_mode unshaded, shadows_disabled;
// Saha kenarı panosu ve tribün önü LED şeridi (3.34): hazır atlas (tools/textures/pano.py). Sıra değişirken yazı kayar.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sira = 0.0;
uniform float sonra = 0.0;
uniform float gecis = 0.0;             // 0..1: yeni sıra yandan girer
uniform float akis = 0.0;              // m/sn/14: LED şerit akışı
uniform float parlak = 1.0;
uniform vec4 flash_col : source_color = vec4(1.0, 0.85, 0.1, 1.0);
uniform float flash = 0.0;
void fragment() {
	float v = clamp(UV.y, 0.0, 1.0);
	float x = UV.x + TIME * akis;
	float r = fract(UV.x * 0.5) < gecis ? sonra : sira;
	vec3 c = textureGrad(atlas, vec2(x, (r + 0.03 + v * 0.94) * 0.125), dFdx(vec2(UV.x, UV.y * 0.1175)), dFdy(vec2(UV.x, UV.y * 0.1175))).rgb;
	c = mix(c, flash_col.rgb, clamp(flash, 0.0, 1.0) * (0.35 + 0.45 * step(0.5, fract(TIME * 3.0 + UV.x * 2.0))));
	float aa = max(fwidth(v), 0.002);
	float bevel = smoothstep(0.036 - aa, 0.036 + aa, min(v, 1.0 - v));
	float join = abs(fract(UV.x * 4.0 + 0.5) - 0.5);
	float seam = 1.0 - smoothstep(0.001, 0.005 + fwidth(UV.x), join);
	ALBEDO = mix(vec3(0.045, 0.063, 0.083), c * parlak * (1.035 - v * 0.105) * (1.0 - 0.22 * seam), bevel);
}
