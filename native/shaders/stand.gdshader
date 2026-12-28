shader_type spatial;
render_mode unshaded, shadows_disabled;
// Tribün basamak yüzleri: UV.x koltuk sırası (1 birim = 1 koltuk), UV.y alt->üst. Koridorlarda koltuk yok.
uniform vec3 seat_a : source_color = vec3(0.1, 0.2, 0.6);
uniform vec3 seat_b : source_color = vec3(0.85, 0.85, 0.88);
uniform vec3 concrete : source_color = vec3(0.45, 0.46, 0.5);
uniform float block = 26.0;
uniform vec3 merdiven : source_color = vec3(0.3, 0.42, 0.55);
// 3.6: boş koltuklarda oturan seyirci (baş + omuz silüeti); kartı olmayan koltuklar da dolu görünür
uniform float fill = 0.0;
uniform vec3 fan_a : source_color = vec3(0.1, 0.2, 0.6);
uniform vec3 fan_b : source_color = vec3(0.9, 0.9, 0.9);
uniform vec3 away_a : source_color = vec3(0.7, 0.1, 0.1);
uniform vec3 away_b : source_color = vec3(0.1, 0.1, 0.1);
uniform float away_x = -60.0;
uniform float light_k = 1.0;
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float cell = fract(UV.x);
	float fw = fwidth(UV.x);
	float seat = smoothstep(0.06, 0.06 + fw * 1.5, cell) * (1.0 - smoothstep(0.94 - fw * 1.5, 0.94, cell));
	seat *= smoothstep(0.18, 0.24, UV.y) * (1.0 - smoothstep(0.92, 0.98, UV.y));
	float b = step(0.5, fract(floor(UV.x / block) * 0.5));
	vec3 sc = mix(seat_a, seat_b, b * 0.0 + step(0.82, fract(UV.x / block)));
	// koridorlar: uzun kenarda x, kale arkasında z sabit çizgileri
	float aisle = 0.0;
	if (abs(wp.z) > 40.0 && abs(wp.x) < 60.0) {
		float ax = abs(fract((wp.x + 12.0) / 24.0) - 0.5) * 24.0;
		aisle = 1.0 - step(0.75, ax);
	} else if (abs(wp.x) > 60.0 && abs(wp.z) < 33.0) {
		float az = abs(fract((wp.z + 13.0) / 26.0) - 0.5) * 26.0;
		aisle = 1.0 - step(0.75, az);
	}
	seat *= 1.0 - aisle;
	vec3 col = mix(aisle > 0.5 ? merdiven : concrete, sc * (0.45 + 0.35 * UV.y), seat);
	if (fill > 0.0 && aisle < 0.5) {
		float row = floor(wp.y * 2.5 + 0.5);
		float sid = floor(UV.x);
		float h = fract(sin(sid * 12.9898 + row * 78.233) * 43758.5453);
		if (h < fill) {
			float h2 = fract(h * 91.37 + row * 0.173);
			float h3 = fract(h * 53.11 + sid * 0.071);
			// oturan kişi: ayakta duran atlasın üst yarısı
			vec2 m = vec2(cell + (h3 - 0.5) * 0.1, UV.y);
			if (m.x > 0.02 && m.x < 0.98) {
				vec4 t = texture(atlas, vec2((floor(h2 * 8.0) + m.x) / 8.0, (1.0 - (0.36 + m.y * 0.64)) * 0.5));
				if (t.a > 0.45) {
					bool away = wp.x < away_x && abs(wp.z) < 26.0;
					vec3 ta = away ? away_a : fan_a;
					vec3 tb = away ? away_b : fan_b;
					vec3 casual = h3 < 0.5 ? vec3(0.8, 0.81, 0.84) : (h3 < 0.72 ? vec3(0.42, 0.46, 0.55) : (h3 < 0.86 ? vec3(0.06, 0.065, 0.09) : vec3(0.1, 0.16, 0.34)));
					vec3 shirt = (h2 < (away ? 0.55 : 0.42) ? ta : (h2 < (away ? 0.68 : 0.52) ? tb : casual)) * (0.7 + 0.3 * fract(h * 17.0));
					vec3 skin = mix(vec3(0.9, 0.74, 0.6), vec3(0.42, 0.29, 0.2), fract(h * 29.0) * fract(h * 7.0));
					col = (shirt * t.g + skin * t.b + vec3(0.07, 0.055, 0.045) * clamp(1.0 - t.g - t.b, 0.0, 1.0)) * t.r * light_k;
				}
			}
		}
	}
	// Derin sıralar daha loş, ilk sıra saha ışığını alır.
	float canopy = smoothstep(2.0, 19.0, wp.y);
	float level = mix(0.96, 0.61, canopy);
	vec3 base = mix(vec3(dot(col, vec3(0.26, 0.62, 0.12))), col, 0.87);
	ALBEDO = base * level + (OUTPUT_IS_SRGB ? vec3(0.014, 0.023, 0.038) : vec3(0.001, 0.002, 0.004));
}
