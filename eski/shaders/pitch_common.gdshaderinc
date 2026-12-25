// Saha (3.34): kareli biçilmiş, eşit aydınlanan parlak çim; aşınma ve çizgiler hazır dokudan (tools/textures/saha_tribun.py).
// Işık hesabı yok (unshaded): ekranda görülen renk doğrudan buradaki renktir.
uniform float half_x = 54.0;
uniform float half_z = 35.0;
uniform vec3 acik : source_color = vec3(0.404, 0.63, 0.267);
uniform vec3 koyu : source_color = vec3(0.318, 0.522, 0.21);
uniform vec3 worn : source_color = vec3(0.5, 0.52, 0.27);
uniform vec3 cizgi : source_color = vec3(0.945, 0.945, 0.82);
uniform vec3 hali : source_color = vec3(0.6, 0.1, 0.34);       // kale arkası panoların ardındaki zemin
uniform float bant_x = 5.4;
uniform float bant_z = 5.0;
uniform sampler2D cim : filter_linear_mipmap, repeat_enable;      // R büyük leke, G orta, B ince, A yatık çim teli
uniform sampler2D saha : filter_linear_mipmap, repeat_disable;    // çeyrek saha: R çizgi kenarına uzaklık, G aşınma
varying vec3 wp;

vec3 cim_rengi(vec2 p, out float L, out vec4 na, out vec4 nb) {
	float aa = max(fwidth(p.x), fwidth(p.y)) * 0.6 + 0.003;
	na = texture(cim, p * 0.0125);
	nb = texture(cim, p * vec2(0.097, 0.113));
	// iki yönde biçme: iki şerit takımı üst üste binince üç ton (açık, orta, koyu)
	vec2 u = (p + vec2(half_x, half_z)) / vec2(bant_x, bant_z) + (nb.gb - 0.5) * 0.035;
	vec2 f = abs(fract(u * 0.5) - 0.5) * 2.0;                       // 0..1 üçgen dalga
	vec2 w = 0.035 + fwidth(u) * 0.8;
	vec2 s = smoothstep(0.5 - w, 0.5 + w, f);
	vec3 col = mix(koyu, acik, s.x * 0.56 + s.y * 0.44);
	float yakin = 1.0 - smoothstep(0.012, 0.09, aa);
	col *= 1.0 + (na.r - 0.5) * 0.1 + (nb.g - 0.5) * 0.07 + ((nb.b - 0.5) * 0.16 + (nb.a - 0.5) * 0.12) * (0.35 + 0.65 * yakin);
	if (yakin > 0.0) {
		vec4 nc = texture(cim, p * vec2(1.9, 1.7));
		col *= 1.0 + ((nc.b - 0.5) * 0.34 + (nc.a - 0.5) * 0.34) * yakin;
	}
	vec2 q = abs(p);
	vec3 mp = texture(saha, q / vec2(61.44, 42.24), -1.6).rgb;
	col = mix(col, worn * (0.75 + 0.5 * nb.g), clamp(mp.g * (0.1 + 0.4 * na.g), 0.0, 0.26));
	if (q.x > half_x + 3.7) col = hali * (0.92 + 0.12 * nb.g);
	else if (q.x > half_x + 2.0 || q.y > half_z + 2.0) col = mix(koyu, acik, 0.25) * (0.94 + na.g * 0.1);
	float d = (0.5 - mp.r) * 0.8;                              // m, eksi: çizginin içi
	float fd = mix(fwidth(p.y), fwidth(p.x), mp.b) * 0.6 + 0.004;     // çizgiye dik yönde yarım piksel
	d += 0.012; d -= clamp(fd * 0.9 - 0.06, 0.0, 0.2);             // uzakta en az bir piksel kalın: kesik kesik görünmez
	L = (1.0 - smoothstep(-min(fd, 0.18), min(fd, 0.18), d)) * mix(1.0, 0.82, smoothstep(0.08, 0.25, fd)) * min(1.0, 0.3 / fd) * step(q.x, 60.0) * step(q.y, 41.5);
	L *= 0.94 + 0.08 * nb.g;
	return mix(col, cizgi, L * 0.96);
}
