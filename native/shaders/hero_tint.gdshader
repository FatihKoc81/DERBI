shader_type canvas_item;
// Menü kahraman figürü: forma maskesindeki pikseller takım rengine boyanır (gölge/ışık parlaklıktan korunur).
uniform sampler2D mask_tex : filter_linear;
uniform vec3 target : source_color = vec3(0.1, 0.3, 0.9);
uniform float ref_lum = 0.27;
uniform float amount = 1.0;
uniform float fade_bottom = 0.18;
uniform float fade_left = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float m = texture(mask_tex, UV).r * amount;
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float k = clamp(lum / ref_lum, 0.0, 2.4);
	vec3 tc = target * k;
	// çok açık hedef (beyaz forma) parlak bölgelerde doygunluğu taşmasın
	tc = mix(tc, vec3(lum * 2.2), clamp(dot(target, vec3(0.333)) - 0.75, 0.0, 1.0) * 0.6);
	c.rgb = mix(c.rgb, clamp(tc, 0.0, 1.0), m);
	c.a *= smoothstep(1.0, 1.0 - fade_bottom, UV.y);
	if (fade_left > 0.0) { c.a *= smoothstep(0.0, fade_left, UV.x); }
	COLOR = c;
}
