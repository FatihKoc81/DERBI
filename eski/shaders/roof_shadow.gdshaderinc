// 3.3: çatı gölgesi (analitik, gölge haritası gerektirmez; tüm kalite düzeylerinde çalışır).
// sun_g.xyz: güneşe doğru birim yön, sun_g.w: gölge gücü (gece 0). Çatı iç kenarı: tribün halkasından 8.5 m içeride, y ≈ 21.6.
global uniform vec4 sun_g;
float roof_sd(vec2 p) {
	vec2 q = abs(p) - vec2(52.5, 33.0);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 9.0;
}
float roof_shadow(vec3 w) {
	if (sun_g.w <= 0.0 || sun_g.y <= 0.05) return 0.0;
	float h = 21.6 - w.y;
	if (h <= 0.0) return 0.0;
	vec2 p = w.xz + sun_g.xz / sun_g.y * h;
	float pen = 0.25 + h * 0.025;
	return smoothstep(8.5 - pen, 8.5 + pen, roof_sd(p)) * sun_g.w;
}
// gölgede doğrudan güneş yok: gökyüzü ışığı kalır (soğuk ton)
vec3 roof_tint(float s) { return mix(vec3(1.0), vec3(0.47, 0.52, 0.62), s); }
// oyuncular gölgede de seçilsin (yayın kamerası pozu yüze göre ayarlar): daha hafif ve nötr gölge
vec3 roof_tint_p(float s) { return mix(vec3(1.0), vec3(0.76, 0.78, 0.82), s); }
