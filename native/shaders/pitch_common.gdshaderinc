// Çatı gölgesi ve çim rengi, saha ve oyuncuların düşen gölgeleri arasında paylaşılır.
#include "res://shaders/roof_shadow.gdshaderinc"
uniform float flood = 0.0;
uniform float half_x = 54.0;
uniform float half_z = 35.0;
uniform vec3 acik : source_color = vec3(0.365, 0.605, 0.245);
uniform vec3 koyu : source_color = vec3(0.272, 0.475, 0.188);
uniform vec3 worn : source_color = vec3(0.5, 0.52, 0.27);
uniform vec3 cizgi : source_color = vec3(0.97, 0.98, 0.95);
uniform vec3 dis : source_color = vec3(0.42, 0.57, 0.22);        // çizgilerin dışındaki açık, sarımsı çim
uniform float bant_x = 6.0;                                       // Özgün saha biçim düzeni: 6 m enine şeritler
uniform sampler2D cim : filter_linear_mipmap, repeat_enable;      // R büyük leke, G orta, B ince, A yatık çim teli
uniform sampler2D saha : filter_linear_mipmap, repeat_disable;    // çeyrek saha: R çizgi kenarına uzaklık, G aşınma
varying vec3 wp;

vec3 cim_rengi(vec2 p, out float L, out vec4 na, out vec4 nb) {
	float aa = max(fwidth(p.x), fwidth(p.y)) * 0.6 + 0.003;
	na = texture(cim, p * 0.0125);
	nb = texture(cim, p * vec2(0.097, 0.113));
	// enine geniş şeritler; bakış alçaldıkça (uzak yarı) fark yumuşar, üstünde çok hafif boyuna ikinci iz
	float u = p.x / bant_x + (nb.g - 0.5) * 0.03;
	float f = abs(fract(u * 0.5 + 0.25) - 0.5) * 2.0;
	float w = 0.009 + fwidth(u) * 0.76;
	float s = smoothstep(0.5 - w, 0.5 + w, f);
	float uz = 1.0 - smoothstep(-26.0, 14.0, p.y);
	vec3 col = mix(koyu, acik, mix(0.5, s, mix(0.96, 0.71, uz)));
	// Çapraz biçim izleri ve projektör dağılımı. Pikseller arasında rastgelelik yok.
	float cross_cut = smoothstep(0.44, 0.56, abs(fract((p.y + 0.18 * na.g) / 11.65 + 0.25) - 0.5) * 2.0);
	// Biçme silindiri izleri ve farklı yönlerden ışık alan ince çim demetleri.
	float reel = abs(fract(p.x * 0.33333 + (nb.b - 0.5) * 0.021) - 0.5);
	float wheel = 1.0 - smoothstep(0.0, 0.025 + aa * 0.38, abs(reel - 0.32));
	float grain = (nb.r - 0.5) * 0.11 + (nb.a - 0.5) * 0.10;
	col *= mix(1.025, 0.91, uz) * (0.985 + 0.034 * cross_cut + grain - 0.019 * wheel);
	// Subtle irregular blade orientation and moisture patch. Uses existing sampled noise.
	float turf_patch = smoothstep(0.25, 0.77, na.r * 0.72 + na.g * 0.28);
	vec3 turf_tint = mix(vec3(0.975, 1.005, 0.965), vec3(1.035, 1.015, 0.92), turf_patch);
	col *= turf_tint * (0.982 + 0.036 * turf_patch);

	// Alan kenarları projektörlerden daha az ışık alır.
	col *= 1.0 - smoothstep(31.8, 39.5, abs(p.y)) * 0.115;
	vec2 field = p / vec2(54.0, 35.0);
	float falloff = 1.0 - smoothstep(0.48, 1.56, dot(field, field));
	vec2 rig = abs(field) - vec2(0.55, 0.44);
	float coverage = max(0.0, 1.0 - dot(rig, rig) * 2.25);
	float light = 0.86 + 0.10 * falloff + 0.12 * coverage;
	col *= mix(vec3(1.0), vec3(0.958, 1.0, 1.006) * light, flood);
	float yakin = 1.0 - smoothstep(0.012, 0.09, aa);
	col *= 1.0 + (na.r - 0.5) * 0.2 + (na.g - 0.5) * 0.1 + (nb.g - 0.5) * 0.12 + ((nb.b - 0.5) * 0.16 + (nb.a - 0.5) * 0.12) * (0.35 + 0.65 * yakin);
	if (yakin > 0.0) {
		vec4 nc = texture(cim, p * vec2(1.9, 1.7));
		float blades = (nc.b - 0.5) * 0.47 + (nc.a - 0.5) * 0.43;
		col *= 1.0 + blades * yakin;
		col += vec3(0.048, 0.054, 0.020) * smoothstep(0.58, 0.91, nc.a) * yakin;
	}
	vec2 q = abs(p);
	vec3 mp = texture(saha, q / vec2(61.44, 42.24), -1.6).rgb;
	col = mix(col, worn * (0.75 + 0.5 * nb.g), clamp(mp.g * (0.1 + 0.4 * na.g), 0.0, 0.26));
	// Kale ağzında kramponların söktüğü çim ve penaltı noktasında parçalı aşınma.
	vec2 goal_area = (q - vec2(52.4, 0.0)) * vec2(0.29, 0.21);
	vec2 pen = (q - vec2(43.0, 0.0)) * vec2(0.83, 0.75);
	float traffic = 1.0 - smoothstep(0.08, 1.4, min(dot(goal_area, goal_area), dot(pen, pen)));
	col = mix(col, worn * (0.74 + nb.r * 0.43), traffic * smoothstep(0.23, 0.78, nb.g * 0.64 + nb.b * 0.36) * 0.53);
	float dk = max(q.x - half_x, q.y - half_z);
	if (dk > 0.3) {
		vec3 dc = dis * (0.86 + 0.2 * nb.g + 0.14 * na.r);
		col = mix(col, dc, smoothstep(0.3, 0.55, dk));
		if (dk > 3.9) col = mix(col, vec3(0.33, 0.35, 0.4), smoothstep(3.9, 4.2, max(dk, length(max(q - vec2(half_x - 1.5, half_z - 2.0), 0.0)) - 5.9)));
	}
	float d = (0.5 - mp.r) * 0.8;                              // m, eksi: çizginin içi
	float fd = mix(fwidth(p.y), fwidth(p.x), mp.b) * 0.6 + 0.004;     // çizgiye dik yönde yarım piksel
	d += 0.012; d -= clamp(fd * 0.9 - 0.06, 0.0, 0.2);             // uzakta en az bir piksel kalın: kesik kesik görünmez
	L = (1.0 - smoothstep(-min(fd, 0.18), min(fd, 0.18), d)) * mix(1.0, 0.82, smoothstep(0.08, 0.25, fd)) * min(1.0, 0.3 / fd) * step(q.x, 60.0) * step(q.y, 41.5);
	// Köşe yayı, dört yönde aynı yarıçap. Uzaktan çizgi piksellerini yumuşat.
	float arc = abs(length(q - vec2(half_x, half_z)) - 1.0);
	L = max(L, (1.0 - smoothstep(max(0.0, 0.048-aa), 0.048+aa, arc)) * step(dk, 0.0) * min(1.0, 0.1/aa));
	L *= 0.94 + 0.08 * nb.g;
	float shade = roof_shadow(vec3(p.x, 0.0, p.y));
	vec3 tint = roof_tint(shade);
	if (!OUTPUT_IS_SRGB) tint *= mix(vec3(1.0), tint, 0.55);
	return mix(col, cizgi, L * 0.96) * tint;
}
