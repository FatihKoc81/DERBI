// Saha (3.34): kareli biçilmiş, eşit aydınlanan parlak çim; aşınma ve çizgiler hazır dokudan (tools/textures/saha_tribun.py).
// Işık hesabı yok (unshaded): ekranda görülen renk doğrudan buradaki renktir.
uniform float half_x = 54.0;
uniform float half_z = 35.0;
uniform vec3 acik : source_color = vec3(0.404, 0.63, 0.267);
uniform vec3 koyu : source_color = vec3(0.318, 0.522, 0.21);
uniform vec3 worn : source_color = vec3(0.5, 0.52, 0.27);
uniform vec3 cizgi : source_color = vec3(0.97, 0.98, 0.95);
uniform vec3 dis : source_color = vec3(0.42, 0.57, 0.22);        // çizgilerin dışındaki açık, sarımsı çim
uniform float bant_x = 6.0;                                       // EA yayın karesinden ölçüldü: ~6 m, yalnız enine şeritler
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
	float w = 0.03 + fwidth(u) * 0.8;
	float s = smoothstep(0.5 - w, 0.5 + w, f);
	float uz = smoothstep(16.0, -30.0, p.y);
	vec3 col = mix(koyu, acik, mix(0.5, s, mix(0.88, 0.45, uz)));
	col *= mix(1.03, 0.93, uz);
	float yakin = 1.0 - smoothstep(0.012, 0.09, aa);
	col *= 1.0 + (na.r - 0.5) * 0.2 + (na.g - 0.5) * 0.1 + (nb.g - 0.5) * 0.12 + ((nb.b - 0.5) * 0.16 + (nb.a - 0.5) * 0.12) * (0.35 + 0.65 * yakin);
	if (yakin > 0.0) {
		vec4 nc = texture(cim, p * vec2(1.9, 1.7));
		col *= 1.0 + ((nc.b - 0.5) * 0.34 + (nc.a - 0.5) * 0.34) * yakin;
	}
	vec2 q = abs(p);
	vec3 mp = texture(saha, q / vec2(61.44, 42.24), -1.6).rgb;
	col = mix(col, worn * (0.75 + 0.5 * nb.g), clamp(mp.g * (0.1 + 0.4 * na.g), 0.0, 0.26));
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
	L *= 0.94 + 0.08 * nb.g;
	return mix(col, cizgi, L * 0.96);
}
