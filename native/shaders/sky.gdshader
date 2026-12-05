shader_type sky;
// Gökyüzü: renk geçişi, güneş, bulutlar (gündüz/akşam) ve yıldızlar (gece). TIME kullanmaz (ışınım haritası bir kez hesaplanır).
uniform vec3 top_col : source_color = vec3(0.2, 0.42, 0.8);
uniform vec3 hor_col : source_color = vec3(0.7, 0.8, 0.92);
uniform vec3 ground_col : source_color = vec3(0.25, 0.27, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 cloud_col : source_color = vec3(1.0);
uniform float clouds = 0.5;
uniform float stars = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += noise(p) * a;
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(hor_col, top_col, pow(clamp(h, 0.0, 1.0), 0.55));
	col = mix(col, ground_col, smoothstep(0.0, -0.08, h));
	if (LIGHT0_ENABLED) {
		float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
		col += sun_col * (pow(s, 900.0) * 6.0 + pow(s, 12.0) * 0.25) * LIGHT0_ENERGY * 0.6;
	}
	if (h > 0.01) {
		vec2 uv = d.xz / (h + 0.12) * 1.6;
		float c = fbm(uv * 1.3 + vec2(3.1, 7.7));
		float cov = smoothstep(1.0 - clouds * 0.75, 1.15 - clouds * 0.5, c + 0.2);
		cov *= smoothstep(0.01, 0.12, h);
		col = mix(col, cloud_col * (0.8 + 0.25 * fbm(uv * 3.0)), cov * 0.85);
		if (stars > 0.0) {
			vec2 g = d.xz / (h + 0.3) * 160.0;
			float st = step(0.9965, hash(floor(g)));
			col += vec3(st * stars * smoothstep(0.08, 0.35, h) * (0.5 + 0.5 * hash(floor(g) + 3.0)));
		}
	}
	COLOR = col;
}
