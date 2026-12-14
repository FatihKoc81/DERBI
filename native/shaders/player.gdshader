shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
// Futbolcu: bölge kimliği COLOR.r içinde (×16). UV: gövde/kafa için açı (0 sol, .25 ön, .5 sağ, .75 arka) ve yükseklik.

uniform vec3 shirt_a : source_color = vec3(0.1, 0.2, 0.7);
uniform vec3 shirt_b : source_color = vec3(1.0);
uniform int pattern = 0;
uniform vec3 trim : source_color = vec3(1.0);
uniform vec3 shorts_c : source_color = vec3(0.08);
uniform vec3 socks_c : source_color = vec3(0.1, 0.2, 0.7);
uniform vec3 band_c : source_color = vec3(1.0);
uniform vec3 boots_c : source_color = vec3(0.05);
uniform vec3 skin_c : source_color = vec3(0.8, 0.6, 0.45);
uniform vec3 hair_c : source_color = vec3(0.1, 0.07, 0.05);
uniform vec3 gloves_c : source_color = vec3(0.95);
uniform vec3 num_c : source_color = vec3(1.0);
uniform vec3 num_o : source_color = vec3(0.05, 0.1, 0.4);
uniform vec3 crest_a : source_color = vec3(1.0);
uniform vec3 crest_b : source_color = vec3(0.1, 0.2, 0.7);
uniform float long_sleeves = 0.0;
uniform float keeper = 0.0;
uniform float beard = 0.0;
uniform int number = 10;
uniform vec3 hairline = vec3(0.77, 0.47, 0.26);   // ön, yan, ense eşikleri (kafa yüksekliği 0..1)
uniform float wet = 0.0;
uniform float glow = 0.0;

varying float region;
varying vec2 kuv;

void vertex() {
	region = COLOR.r * 16.0;
	kuv = UV;
}

float sd_box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// Blok forma rakamı (7 parça, yuvarlatılmış). p: hücre merkezine göre, yükseklik 1 birim. "1" ortalanır.
float digit(vec2 p, int d) {
	int m = 111;
	if (d == 0) m = 63; else if (d == 1) m = 6; else if (d == 2) m = 91; else if (d == 3) m = 79;
	else if (d == 4) m = 102; else if (d == 5) m = 109; else if (d == 6) m = 125; else if (d == 7) m = 7;
	else if (d == 8) m = 127;
	float t = 0.08;
	float w = 0.17;
	float h = 0.41;
	float rr = 0.025;
	if (d == 1) {
		float r1 = sd_box(p - vec2(0.02, 0.0), vec2(t, h + t)) - rr;
		return min(r1, sd_box(p - vec2(-0.06, h - 0.02), vec2(0.07, t * 0.8)) - rr);
	}
	float r = 10.0;
	if ((m & 1) != 0) r = min(r, sd_box(p - vec2(0.0, h), vec2(w + t, t)));
	if ((m & 2) != 0) r = min(r, sd_box(p - vec2(w, h * 0.5), vec2(t, h * 0.5 + t)));
	if ((m & 4) != 0) r = min(r, sd_box(p - vec2(w, -h * 0.5), vec2(t, h * 0.5 + t)));
	if ((m & 8) != 0) r = min(r, sd_box(p - vec2(0.0, -h), vec2(w + t, t)));
	if ((m & 16) != 0) r = min(r, sd_box(p - vec2(-w, -h * 0.5), vec2(t, h * 0.5 + t)));
	if ((m & 32) != 0) r = min(r, sd_box(p - vec2(-w, h * 0.5), vec2(t, h * 0.5 + t)));
	if ((m & 64) != 0) r = min(r, sd_box(p, vec2(w + t, t)));
	return r - rr;
}

float hash2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// x: rakam dolgusu, y: kontur (desenli formada okunsun diye)
vec2 number_mask(vec2 uv) {
	float hx = (0.75 - uv.x) * 1.04;          // metre, izleyiciye göre soldan sağa
	float vy = (uv.y - 0.6) / 0.22;
	if (number < 0 || abs(vy) > 0.8 || abs(hx) > 0.36) return vec2(0.0);
	int n = clamp(number, 0, 99);
	int tens = n / 10;
	int ones = n - tens * 10;
	float d;
	if (tens > 0) {
		d = min(digit(vec2((hx + 0.068) / 0.22, vy), tens), digit(vec2((hx - 0.068) / 0.22, vy), ones));
	} else {
		d = digit(vec2(hx / 0.22, vy), ones);
	}
	float aa = fwidth(d) * 0.8 + 0.004;
	return vec2(1.0 - smoothstep(-aa, aa, d), 1.0 - smoothstep(0.07 - aa, 0.07 + aa, d));
}

// Sol göğüste arma, sağ göğüste kurgusal üretici işareti
vec3 chest_marks(vec2 uv, vec3 col) {
	float hx = (0.25 - uv.x) * 1.0;
	float y = (uv.y - 0.74) * 0.54;
	float fwv = fwidth(hx) * 1.2 + 0.0008;
	// arma (oyuncunun solu = izleyicinin sağı, hx > 0)
	vec2 q = vec2(hx - 0.085, y);
	float sh = max(abs(q.x) - 0.032, abs(q.y + 0.004) - 0.038);
	sh = max(sh, length(vec2(q.x, min(q.y + 0.012, 0.0))) - 0.036 + step(0.0, -q.y - 0.012) * 0.0);
	float shield = 1.0 - smoothstep(-fwv, fwv, sh);
	float inner = 1.0 - smoothstep(-fwv, fwv, sh + 0.006);
	float band = step(abs(q.x), 0.011);
	col = mix(col, crest_a, shield);
	col = mix(col, mix(crest_b, crest_a, band * 0.0 + step(0.0, q.y - 0.012)), inner);
	// üretici işareti (izleyicinin solu)
	vec2 r = vec2(hx + 0.085, y - 0.004);
	float chev = abs(abs(r.x) * 0.9 + r.y - 0.004) - 0.0045;
	chev = max(chev, abs(r.x) - 0.02);
	col = mix(col, trim, 1.0 - smoothstep(-fwv, fwv, chev));
	return col;
}

vec3 shirt_col(vec2 uv) {
	float ang = uv.x * 6.2831853;
	float sx = cos(ang);
	float fz = sin(ang);
	float k = 0.0;
	if (pattern == 1) {
		k = step(0.5, fract(uv.x * 12.0));                       // ince dikey çizgi
	} else if (pattern == 2) {
		k = step(0.5, fract(uv.y * 3.2 + 0.2));                  // yatay şerit
	} else if (pattern == 3) {
		k = step(0.0, sx);                                       // iki yarım
	} else if (pattern == 4) {
		float d = abs(sx * 0.75 - (uv.y - 0.5) * 1.5);           // çapraz kuşak
		k = (1.0 - smoothstep(0.17, 0.2, d)) * step(0.0, fz);
	} else if (pattern == 5) {
		k = 1.0 - smoothstep(0.075, 0.09, abs(uv.y - 0.63));    // göğüs bandı
	} else if (pattern == 6) {
		k = step(0.5, fract(uv.x * 6.0));                        // kalın dikey çizgi
	} else if (pattern == 7) {
		float v = abs(sx) * 0.55 + (1.0 - uv.y) * 0.9;           // V göğüs
		k = (1.0 - smoothstep(0.62, 0.66, v)) * step(0.0, fz) * step(0.55, uv.y);
	}
	return mix(shirt_a, shirt_b, k);
}

float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), u.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), u.x), u.y);
}

// Kumaş: örgü + kıvrımlar + bel/koltuk altı kapanması (albedo çarpanı)
float fabric(vec2 uv, float far) {
	float weave = 1.0 + (sin(uv.x * 900.0) * sin(uv.y * 380.0)) * 0.035 * (1.0 - far);
	float folds = 1.0 - 0.2 * smoothstep(0.35, 0.9, vnoise(vec2(uv.x * 18.0, uv.y * 4.0) + vec2(0.0, uv.x * 3.0)));
	float waist = mix(0.72, 1.0, smoothstep(0.0, 0.16, uv.y));
	float side = 1.0 - 0.14 * pow(abs(cos(uv.x * 6.2831853)), 6.0) * smoothstep(0.55, 0.85, uv.y);
	return weave * folds * waist * side;
}

float g2(float x, float y) { return exp(-x * x - y * y); }

vec3 face_col(vec2 uv, out float rough) {
	vec3 c = skin_c;
	rough = 0.55;
	float fx = (0.25 - uv.x) * 6.2831853 * 0.098;   // yüzde yatay metre
	float my = uv.y * 0.262;                          // çeneden yukarı metre
	float ax = abs(fx);
	if (ax > 0.1) return c;
	float fw = fwidth(my) * 220.0;
	float detail = 1.0 - smoothstep(0.4, 1.2, fw);    // uzakta ince çizgileri çizme (titreşmesin)
	// yumuşak gölgeler: göz çukuru, burun altı, elmacık
	c *= 1.0 - 0.2 * g2((ax - 0.034) / 0.026, (my - 0.124) / 0.017);
	c *= 1.0 - 0.16 * g2(ax / 0.017, (my - 0.083) / 0.007);
	c *= 1.0 - 0.1 * g2(ax / 0.03, (my - 0.03) / 0.012);
	c = mix(c, c * vec3(1.05, 0.9, 0.88), 0.45 * g2((ax - 0.047) / 0.02, (my - 0.094) / 0.018));
	// sakal / kirli sakal
	if (beard > 0.0) {
		float jaw = 1.0 - smoothstep(0.068, 0.086, my - ax * 0.22);
		float side = smoothstep(0.045, 0.075, ax) * (1.0 - smoothstep(0.112, 0.128, my));
		float stache = (1.0 - smoothstep(0.004, 0.008, abs(my - 0.066))) * (1.0 - smoothstep(0.02, 0.028, ax));
		float lips = (1.0 - smoothstep(0.006, 0.01, abs(my - 0.052))) * (1.0 - smoothstep(0.016, 0.024, ax));
		float b = clamp(max(max(jaw, side), stache) - lips, 0.0, 1.0);
		float grain = mix(1.0, 0.65 + 0.35 * hash2(floor(vec2(fx, my) * 1400.0)), detail);
		c = mix(c, hair_c * 1.1, b * clamp(beard, 0.0, 1.0) * 0.72 * grain);
		rough = mix(rough, 0.8, b * beard);
	}
	if (detail > 0.0) {
		float brow = (1.0 - smoothstep(0.0034, 0.0052, abs(my - 0.14 + ax * 0.09 - (ax - 0.034) * (ax - 0.034) * 4.0))) * (1.0 - smoothstep(0.013, 0.02, abs(ax - 0.034)));
		c = mix(c, hair_c * 0.85, brow * detail * 0.9);
		float e = length(vec2((ax - 0.034) / 0.0145, (my - 0.121) / 0.0058));
		float eye = 1.0 - smoothstep(0.82, 1.0, e);
		c = mix(c, mix(vec3(0.8, 0.78, 0.74), skin_c, 0.12), eye * detail);
		float iris = 1.0 - smoothstep(0.0038, 0.005, length(vec2(ax - 0.034, (my - 0.1205) * 0.9)));
		c = mix(c, vec3(0.1, 0.07, 0.05), iris * eye * detail);
		float lid = (1.0 - smoothstep(0.0012, 0.0024, abs(my - 0.121 - 0.0052 * sqrt(max(0.0, 1.0 - pow((ax - 0.034) / 0.0145, 2.0)))))) * (1.0 - smoothstep(0.013, 0.016, abs(ax - 0.034)));
		c = mix(c, vec3(0.08, 0.05, 0.04), lid * detail * 0.85);
		float mline = (1.0 - smoothstep(0.0012, 0.0026, abs(my - 0.056 - ax * ax * 2.5))) * (1.0 - smoothstep(0.016, 0.022, ax));
		float lower = (1.0 - smoothstep(0.003, 0.005, abs(my - 0.0505))) * (1.0 - smoothstep(0.012, 0.018, ax));
		c = mix(c, c * vec3(0.86, 0.68, 0.66), lower * detail);
		c = mix(c, skin_c * vec3(0.45, 0.3, 0.28), mline * detail);
	}
	return c;
}

void fragment() {
	int rg = int(region + 0.5);
	vec3 col = skin_c;
	float rough = 0.55;
	float spec = 0.35;
	if (rg == 1) {
		col = shirt_col(kuv);
		vec2 nm = number_mask(kuv);
		col = mix(col, num_o, nm.y);
		col = mix(col, num_c, nm.x);
		col = chest_marks(kuv, col);
		col *= fabric(kuv, clamp(fwidth(kuv.x) * 300.0, 0.0, 1.0));
		rough = 0.72;
	} else if (rg == 12) {
		col = shirt_a;
		rough = 0.68;
	} else if (rg == 2) {
		col = trim;
		rough = 0.6;
	} else if (rg == 3) {
		col = shorts_c * (0.86 + 0.14 * smoothstep(0.0, 0.3, kuv.y)) * (1.0 - 0.1 * smoothstep(0.4, 0.9, vnoise(kuv * vec2(14.0, 5.0))));
		rough = 0.66;
	} else if (rg == 4) {
		col = socks_c * (0.92 + 0.08 * sin(kuv.y * 260.0));
		rough = 0.85;
	} else if (rg == 5) {
		col = band_c;
		rough = 0.8;
	} else if (rg == 6) {
		col = boots_c;
		rough = 0.28;
		spec = 0.65;
	} else if (rg == 7) {
		float fr = sin(kuv.x * 6.2831853);
		float thr = fr > 0.0 ? mix(hairline.y, hairline.x, fr) : mix(hairline.y, hairline.z, -fr);
		thr += (vnoise(vec2(kuv.x * 90.0, 0.0)) - 0.5) * 0.035;
		if (kuv.y < thr) discard;
		float fwh = fwidth(kuv.x) * 520.0;
		float strand = mix(0.78 + 0.22 * sin(kuv.x * 520.0 + sin(kuv.y * 55.0) * 2.5), 0.9, smoothstep(0.5, 1.5, fwh));
		col = hair_c * strand * (0.85 + 0.15 * smoothstep(thr, thr + 0.08, kuv.y));
		col *= 0.8 + 0.4 * vnoise(vec2(kuv.x * 60.0, kuv.y * 8.0));
		col += hair_c * 0.6 * smoothstep(0.82, 0.9, kuv.y) * (1.0 - smoothstep(0.9, 0.96, kuv.y)) * (0.5 + 0.5 * sin(kuv.x * 300.0));
		rough = 0.62;
		spec = 0.42;
	} else if (rg == 8) {
		col = mix(skin_c, gloves_c, keeper);
	} else if (rg == 9) {
		col = mix(skin_c, shirt_a, long_sleeves);
		rough = mix(0.55, 0.68, long_sleeves);
	} else if (rg == 10) {
		col = face_col(kuv, rough);
	}
	// Deri: hafif renk dalgalanması + ışık geçirgenliği (plastik görünmesin)
	bool skin = rg == 10 || rg == 0 || (rg == 9 && long_sleeves < 0.5) || (rg == 8 && keeper < 0.5);
	if (skin) {
		col *= 0.93 + 0.1 * vnoise(kuv * vec2(40.0, 60.0));
		BACKLIGHT = skin_c * vec3(0.55, 0.28, 0.2);
		spec = 0.28;
		rough = max(rough, 0.5);
	}
	ALBEDO = col;
	ROUGHNESS = mix(rough, rough * 0.55, wet);
	SPECULAR = spec;
	RIM = (skin ? 0.12 : 0.3) + glow * 0.5;
	RIM_TINT = 0.55;
	EMISSION = col * glow * 0.18;
}
