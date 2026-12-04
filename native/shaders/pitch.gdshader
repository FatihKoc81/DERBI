shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
// Saha: biçilmiş çim şeritleri, gürültü ve analitik çizgiler (her çözünürlükte keskin).
uniform float half_x = 54.0;
uniform float half_z = 35.0;
uniform float line_w = 0.12;
uniform vec3 g1 = vec3(0.085, 0.27, 0.085);
uniform vec3 g2 = vec3(0.065, 0.22, 0.07);
uniform float checker = 0.0;
varying vec3 wp;

float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), u.x), mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), u.x), u.y);
}
float seg(float d, float aa){ return 1.0 - smoothstep(line_w * 0.5 - aa, line_w * 0.5 + aa, d); }
float box_outline(vec2 p, vec2 c, vec2 h, float aa){
	vec2 q = abs(p - c) - h;
	float outside = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	return seg(abs(outside), aa);
}
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 p = wp.xz;
	float aa = max(fwidth(p.x), fwidth(p.y)) * 0.9 + 0.004;
	float stripe = step(0.5, fract((p.x + half_x) / 12.0 * 2.0 * 0.5));
	float ring = step(0.5, fract(length(p) / 9.0)) * 0.0;
	float n = noise(p * 1.7) * 0.5 + noise(p * 7.0) * 0.3 + noise(p * 0.15) * 0.4;
	float across = step(0.5, fract((p.y + half_z) / 10.0 * 0.5));
	float k = stripe + ring;
	vec3 col = mix(g1, g2, k);
	col *= 1.0 + (across - 0.5) * checker * (k > 0.5 ? -1.0 : 1.0);
	col *= (0.86 + n * 0.24);
	bool inside = abs(p.x) <= half_x + 0.1 && abs(p.y) <= half_z + 0.1;
	if (!inside) col *= 0.78;
	float L = 0.0;
	L = max(L, box_outline(p, vec2(0.0), vec2(half_x, half_z), aa));
	L = max(L, seg(abs(p.x), aa) * step(abs(p.y), half_z));
	L = max(L, seg(abs(length(p) - 9.15), aa));
	L = max(L, 1.0 - smoothstep(0.18, 0.18 + aa, length(p)));
	for (int s = 0; s < 2; s++){
		float sx = s == 0 ? -1.0 : 1.0;
		vec2 gl = vec2(sx * half_x, 0.0);
		L = max(L, box_outline(p, gl - vec2(sx * 8.25, 0.0), vec2(8.25, 20.16), aa) * step(abs(p.x), half_x + 0.01));
		L = max(L, box_outline(p, gl - vec2(sx * 2.75, 0.0), vec2(2.75, 9.16), aa) * step(abs(p.x), half_x + 0.01));
		vec2 spot = gl - vec2(sx * 11.0, 0.0);
		L = max(L, 1.0 - smoothstep(0.16, 0.16 + aa, length(p - spot)));
		float arc = seg(abs(length(p - spot) - 9.15), aa) * step(16.5, abs(p.x - gl.x) * 1.0 + 0.0 * sx) ;
		arc *= step(abs(gl.x - p.x), 20.0);
		L = max(L, arc * step(abs(p.x), half_x));
		for (int t = 0; t < 2; t++){
			float sz = t == 0 ? -1.0 : 1.0;
			vec2 corner = vec2(sx * half_x, sz * half_z);
			float ca = seg(abs(length(p - corner) - 1.0), aa) * step(abs(p.x), half_x) * step(abs(p.y), half_z);
			L = max(L, ca);
		}
	}
	col = mix(col, vec3(0.93, 0.95, 0.92), L * 0.92);
	ALBEDO = col;
	ROUGHNESS = 0.92 - L * 0.2;
	SPECULAR = 0.18;
}
