shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Tribün basamak yüzleri: UV.x koltuk sırası (1 birim = 1 koltuk), UV.y alt->üst. Koridorlarda koltuk yok.
uniform vec3 seat_a : source_color = vec3(0.1, 0.2, 0.6);
uniform vec3 seat_b : source_color = vec3(0.85, 0.85, 0.88);
uniform vec3 concrete : source_color = vec3(0.45, 0.46, 0.5);
uniform float block = 26.0;
varying vec3 wp;
#include "res://shaders/roof_shadow.gdshaderinc"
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
	vec3 col = mix(concrete * (0.9 + 0.1 * UV.y), sc * (0.75 + 0.35 * UV.y), seat);
	ALBEDO = col * roof_tint(roof_shadow(wp));
	ROUGHNESS = mix(0.92, 0.5, seat);
	SPECULAR = mix(0.15, 0.4, seat);
}
