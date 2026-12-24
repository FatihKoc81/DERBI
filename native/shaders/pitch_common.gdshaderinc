// Saha (3.33): biçilmiş çim şeritleri, çim dokusu, aşınma ve çizgiler hazır dokudan okunur (tools/textures/saha_tribun.py).
// Eskiden piksel başına 10 gürültü ve 20 çizgi hesabı vardı; saha ekranın çoğunu kapladığı için telefonu yavaşlatıyordu.
uniform float half_x = 54.0;
uniform float half_z = 35.0;
uniform vec3 g1 : source_color = vec3(0.19, 0.4, 0.12);
uniform vec3 g2 : source_color = vec3(0.14, 0.31, 0.09);
uniform vec3 worn : source_color = vec3(0.34, 0.3, 0.17);
uniform vec3 surround : source_color = vec3(0.1, 0.27, 0.07);
uniform float pattern = 0.0;
uniform float stripe_w = 5.4;
uniform float stripe_k = 0.68;
uniform float wet = 0.0;
uniform sampler2D cim : filter_linear_mipmap, repeat_enable;      // R büyük leke, G orta, B ince, A yatık çim teli
uniform sampler2D saha : filter_linear_mipmap, repeat_disable;    // çeyrek saha: R çizgi kenarına uzaklık, G aşınma
varying vec3 wp;
#include "res://shaders/roof_shadow.gdshaderinc"

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

vec3 cim_rengi(vec2 p, vec3 vw, out float L, out vec4 na, out vec4 nb) {
	float aa = max(fwidth(p.x), fwidth(p.y)) * 0.6 + 0.003;
	na = texture(cim, p * 0.0125);
	nb = texture(cim, p * vec2(0.097, 0.113));
	float u = (p.x + half_x) / stripe_w;
	float fu = fract(u);
	float s = mod(floor(u) + (pattern > 0.5 ? floor((p.y + half_z) / stripe_w) : 0.0), 2.0);
	float edge = smoothstep(0.0, 0.06, min(fu, 1.0 - fu));
	vec3 col = mix(g1, g2, 0.5 + (s - 0.5) * edge * stripe_k);
	col *= 1.0 + 0.06 * (s * 2.0 - 1.0) * clamp(vw.x * 1.6, -1.0, 1.0) * edge;
	col *= 0.86 + na.r * 0.17 + na.g * 0.1 + (nb.b - 0.5) * 0.34 + (nb.a - 0.5) * 0.2 + (nb.g - 0.5) * 0.12;
	col = mix(col, col * vec3(1.12, 1.03, 0.82), smoothstep(0.5, 0.8, na.r) * 0.3);
	float near_k = 1.0 - smoothstep(0.015, 0.07, aa);
	if (near_k > 0.0) {
		vec4 nc = texture(cim, p * vec2(1.9, 1.7));
		col *= 1.0 + ((nc.b - 0.5) * 0.55 + (nc.a - 0.5) * 0.5) * near_k;
	}
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(vec3(lum), col, 0.82) * vec3(1.02, 1.0, 0.94);
	vec2 q = abs(p);
	vec2 mp = texture(saha, q / vec2(61.44, 42.24)).rg;
	col = mix(col, worn * col.g * 2.2 * (0.7 + 0.6 * nb.g), clamp(mp.g * (0.35 + 0.6 * na.g), 0.0, 0.5));
	float disi = step(half_x + 1.8, q.x) + step(half_z + 1.8, q.y);
	if (disi > 0.0) col = surround * (0.75 + na.g * 0.3 + nb.g * 0.12);
	float d = (0.5 - mp.r) * 0.8;                              // m, eksi: çizginin içi
	L = (1.0 - smoothstep(-aa, aa, d)) * min(1.0, 0.1 / aa) * step(q.x, 60.0) * step(q.y, 41.5);
	L *= 0.9 + 0.12 * nb.g;
	return mix(col, vec3(0.74, 0.76, 0.72), L * 0.86);
}
