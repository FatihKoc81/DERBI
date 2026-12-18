shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Tribün basamak yüzleri: UV.x koltuk sırası (1 birim = 1 koltuk), UV.y alt->üst. Koridorlarda koltuk yok.
uniform vec3 seat_a : source_color = vec3(0.1, 0.2, 0.6);
uniform vec3 seat_b : source_color = vec3(0.85, 0.85, 0.88);
uniform vec3 concrete : source_color = vec3(0.45, 0.46, 0.5);
uniform float block = 26.0;
// 3.6: boş koltuklarda oturan seyirci (baş + omuz silüeti); kartı olmayan koltuklar da dolu görünür
uniform float fill = 0.0;
uniform vec3 fan_a : source_color = vec3(0.1, 0.2, 0.6);
uniform vec3 fan_b : source_color = vec3(0.9, 0.9, 0.9);
uniform vec3 away_a : source_color = vec3(0.7, 0.1, 0.1);
uniform vec3 away_b : source_color = vec3(0.1, 0.1, 0.1);
uniform float away_x = -60.0;
uniform float light_k = 1.0;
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
	float fanpx = 0.0;
	if (fill > 0.0 && aisle < 0.5) {
		float row = floor(wp.y * 2.5 + 0.5);
		float sid = floor(UV.x);
		float h = fract(sin(sid * 12.9898 + row * 78.233) * 43758.5453);
		if (h < fill) {
			float h2 = fract(h * 91.37 + row * 0.173);
			float h3 = fract(h * 53.11 + sid * 0.071);
			float H = wp.y > 8.0 ? 0.56 : 0.4;
			float s = H / 0.5;
			float bob = sin(TIME * (1.1 + h2) + h * 40.0) * 0.006;
			vec2 m = vec2((cell - 0.5 + (h3 - 0.5) * 0.12) * 0.55, UV.y * H - bob) / s;
			vec2 q = abs(m - vec2(0.0, 0.11)) - vec2(0.16 + 0.03 * h2, 0.13) + 0.08;
			float sh = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.08;
			vec2 hc = vec2((h2 - 0.5) * 0.03, 0.335);
			float hd = length(m - hc) - 0.083;
			if (min(sh, hd) < 0.0) {
				bool away = wp.x < away_x && abs(wp.z) < 26.0;
				vec3 ta = away ? away_a : fan_a;
				vec3 tb = away ? away_b : fan_b;
				vec3 casual = h3 < 0.25 ? vec3(0.08, 0.08, 0.09) : (h3 < 0.45 ? vec3(0.25, 0.26, 0.3) : (h3 < 0.6 ? vec3(0.78, 0.78, 0.76) : (h3 < 0.75 ? vec3(0.42, 0.36, 0.28) : vec3(0.16, 0.22, 0.36))));
				vec3 shirt = h2 < (away ? 0.55 : 0.42) ? ta : (h2 < (away ? 0.68 : 0.52) ? tb : casual);
				shirt *= 0.7 + 0.3 * fract(h * 17.0);
				vec3 skin = mix(vec3(0.9, 0.74, 0.6), vec3(0.42, 0.29, 0.2), fract(h * 29.0) * fract(h * 7.0));
				vec3 f = shirt * (0.62 + 0.38 * smoothstep(-0.02, 0.22, m.y));
				if (hd < 0.0) {
					vec2 hp = (m - hc) / 0.083;
					f = skin * (0.6 + 0.4 * sqrt(max(0.0, 1.0 - dot(hp, hp))));
					float hair = fract(h * 3.7);
					if (hp.y > 0.25 + 0.2 * hair) { f = hair < 0.6 ? vec3(0.06, 0.05, 0.04) : vec3(0.25, 0.16, 0.09); }
					if (h3 > 0.88 && hp.y > 0.15) { f = ta * 0.85; }
				}
				col = f * light_k;
				fanpx = 1.0;
			}
		}
	}
	ALBEDO = col * roof_tint(roof_shadow(wp));
	ROUGHNESS = mix(mix(0.92, 0.5, seat), 0.95, fanpx);
	SPECULAR = mix(mix(0.15, 0.4, seat), 0.05, fanpx);
}
