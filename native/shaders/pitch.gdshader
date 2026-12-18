shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Saha: biçilmiş çim (şerit / dama), bakış yönüne göre parlayan şeritler, çim dokusu, kale ağzı aşınması,
// analitik keskin çizgiler, ıslak zemin.
uniform float half_x = 54.0;
uniform float half_z = 35.0;
uniform float line_w = 0.12;
uniform vec3 g1 : source_color = vec3(0.19, 0.4, 0.12);
uniform vec3 g2 : source_color = vec3(0.14, 0.31, 0.09);
uniform vec3 worn : source_color = vec3(0.34, 0.3, 0.17);
uniform vec3 surround : source_color = vec3(0.1, 0.27, 0.07);
uniform float pattern = 0.0;
uniform float stripe_w = 5.4;
uniform float stripe_k = 0.68;          // 3.13: şerit karşıtlığı (yayındaki gibi belirgin ama yumuşak)
uniform float checker = 0.0;
uniform float wet = 0.0;
uniform float wear = 1.0;
varying vec3 wp;
#include "res://shaders/roof_shadow.gdshaderinc"

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float seg(float d, float aa) { return 1.0 - smoothstep(line_w * 0.5 - aa, line_w * 0.5 + aa, d); }
float box_outline(vec2 p, vec2 c, vec2 h, float aa) {
	vec2 q = abs(p - c) - h;
	float outside = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	return seg(abs(outside), aa);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float aa = max(fwidth(p.x), fwidth(p.y)) * 0.6 + 0.003;
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// biçme şeritleri: yumuşak geçiş, çim yatış yönüne göre bakışa bağlı parlaklık (yayında görülen açık/koyu şerit)
	float u = (p.x + half_x) / stripe_w;
	float s = mod(floor(u), 2.0);
	float edge = smoothstep(0.0, 0.06, min(fract(u), 1.0 - fract(u)));
	if (pattern > 0.5) {
		float sz = floor((p.y + half_z) / stripe_w);
		s = mod(floor(u) + sz, 2.0);
	}
	float dirs = s > 0.5 ? 1.0 : -1.0;
	float blade = dirs * clamp(vw.x * 1.6, -1.0, 1.0);
	vec3 col = mix(g1, g2, 0.5 + (s - 0.5) * edge * stripe_k);
	col *= 1.0 + 0.06 * blade * edge;
	float across = step(0.5, fract((p.y + half_z) / 10.0 * 0.5));
	col *= 1.0 + (across - 0.5) * checker * (s > 0.5 ? -1.0 : 1.0);
	// doku katmanları
	float n1 = noise(p * 0.11);
	float n2 = noise(p * 0.85 + 7.0);
	float n3 = noise(p * 5.5 + 3.0);
	col *= 0.86 + n1 * 0.18 + n2 * 0.08 + n3 * 0.05;
	// büyük ölçekli doğal lekeler (sulama/güneş farkı) ve sarımsı-mavimsi ton kayması
	float macro = noise(p * 0.035 + 11.0);
	col *= 0.9 + macro * 0.2;
	col = mix(col, col * vec3(1.1, 1.03, 0.82), smoothstep(0.45, 0.9, noise(p * 0.06 + 31.0)) * 0.45);
	col = mix(col, col * vec3(0.9, 1.0, 1.08), smoothstep(0.5, 0.95, noise(p * 0.05 + 77.0)) * 0.3);
	float near_k = 1.0 - smoothstep(0.015, 0.07, aa);
	col *= 1.0 + (noise(p * 42.0) - 0.5) * 0.22 * near_k;
	col *= 1.0 + (noise(vec2(p.x * 9.0, p.y * 95.0)) - 0.5) * 0.16 * near_k;
	// doğal ton: hafif gri-sarı (neon yeşil değil)
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(vec3(lum), col, 0.82) * vec3(1.02, 1.0, 0.94);
	// aşınma: kale ağızları, penaltı noktaları, orta yuvarlak
	float wm = 0.0;
	for (int i = 0; i < 2; i++) {
		float sgn = i == 0 ? -1.0 : 1.0;
		vec2 g = vec2(sgn * (half_x - 2.6), 0.0);
		vec2 q = p - g;
		wm += exp(-(q.x * q.x) / 7.0 - (q.y * q.y) / 10.0) * 0.85;
		vec2 sp = p - vec2(sgn * (half_x - 11.0), 0.0);
		wm += exp(-dot(sp, sp) / 0.9) * 0.6;
		vec2 kq = p - vec2(sgn * (half_x - 0.6), 0.0);
		wm += exp(-(kq.x * kq.x) / 1.2 - (kq.y * kq.y) / 4.0) * 0.6;
	}
	wm += exp(-dot(p, p) / 5.0) * 0.35;
	col = mix(col, worn * col.g * 2.2 * (0.85 + 0.3 * n3), clamp(wm * wear * (0.35 + 0.6 * n2), 0.0, 0.5));
	bool inside = abs(p.x) <= half_x + 1.8 && abs(p.y) <= half_z + 1.8;
	if (!inside) {
		col = surround * (0.85 + n2 * 0.2 + n3 * 0.08);
	}
	// çizgiler
	float L = 0.0;
	L = max(L, box_outline(p, vec2(0.0), vec2(half_x, half_z), aa));
	L = max(L, seg(abs(p.x), aa) * step(abs(p.y), half_z));
	L = max(L, seg(abs(length(p) - 9.15), aa));
	L = max(L, 1.0 - smoothstep(0.11, 0.11 + aa, length(p)));
	for (int si = 0; si < 2; si++) {
		float sxx = si == 0 ? -1.0 : 1.0;
		vec2 gl = vec2(sxx * half_x, 0.0);
		L = max(L, box_outline(p, gl - vec2(sxx * 8.25, 0.0), vec2(8.25, 20.16), aa) * step(abs(p.x), half_x + 0.01));
		L = max(L, box_outline(p, gl - vec2(sxx * 2.75, 0.0), vec2(2.75, 9.16), aa) * step(abs(p.x), half_x + 0.01));
		vec2 spot = gl - vec2(sxx * 11.0, 0.0);
		L = max(L, 1.0 - smoothstep(0.11, 0.11 + aa, length(p - spot)));
		float arc = seg(abs(length(p - spot) - 9.15), aa) * step(16.5, abs(p.x - gl.x));
		arc *= step(abs(gl.x - p.x), 20.0);
		L = max(L, arc * step(abs(p.x), half_x));
		for (int t = 0; t < 2; t++) {
			float sz = t == 0 ? -1.0 : 1.0;
			vec2 corner = vec2(sxx * half_x, sz * half_z);
			float ca = seg(abs(length(p - corner) - 1.0), aa) * step(abs(p.x), half_x) * step(abs(p.y), half_z);
			L = max(L, ca);
		}
		// teknik alan çizgileri (kulübe önü)
		vec2 ta = p - vec2(sxx * 14.0, half_z + 2.0);
		L = max(L, box_outline(ta, vec2(0.0), vec2(4.6, 1.0), aa) * step(half_z + 0.5, p.y) * 0.8);
	}
	L *= 0.88 + 0.12 * n3;
	col = mix(col, vec3(0.74, 0.76, 0.72) * (0.92 + 0.08 * n2), L * 0.86);
	col *= 1.0 - wet * 0.22;
	col *= roof_tint(roof_shadow(wp));
	ALBEDO = col;
	ROUGHNESS = mix(0.82, 0.42, wet) - L * 0.12;
	SPECULAR = mix(0.12, 0.6, wet);
}
