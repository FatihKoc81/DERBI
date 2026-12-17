shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
// Futbolcu (2.8.0): CC0 MakeHuman tabanlı ağ. COLOR.r = parça (×16: 0 gövde, 6 krampon, 7 saç, 13 kaş, 14 göz, 15 kirpik),
// COLOR.g/b/a = kol/kafa/bacak ağırlığı, CUSTOM0.xyz = dinlenme pozundaki konum (forma bölgeleri buna göre çizilir), UV = doku.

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
uniform float wet = 0.0;
uniform float glow = 0.0;
uniform sampler2D skin_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 skin_avg = vec3(0.85, 0.65, 0.53);
uniform sampler2D hair_tex : filter_linear_mipmap, repeat_disable;
uniform float hair_avg = 0.25;
uniform sampler2D brow_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D lash_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D eye_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D boot_tex : filter_linear_mipmap;

const float WAIST = 0.95;
const float HEM = 0.71;
const float BAND = 0.48;
const float SOCK = 0.455;
const float SLEEVE = 1.28;
const float HAND = 0.925;

varying float part;
varying vec4 wc;
varying vec3 rp;
varying vec2 kuv;
#include "res://shaders/roof_shadow.gdshaderinc"

void vertex() {
	part = COLOR.r * 16.0;
	wc = COLOR;
	rp = CUSTOM0.xyz;
	kuv = vec2(fract(atan(rp.z - 0.025, rp.x) / 6.2831853 + 1.0), (rp.y - 0.98) / 0.54);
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


// Sakal / kirli sakal (dinlenme pozunda yüz koordinatları)
float beard_mask(vec3 p) {
	if (beard <= 0.0 || p.z < 0.0) return 0.0;
	float ax = abs(p.x);
	float lower = 1.0 - smoothstep(1.612, 1.62, p.y);
	float chin = smoothstep(1.52, 1.545, p.y + p.z * 0.25);
	float side = smoothstep(0.035, 0.06, ax) * (1.0 - smoothstep(1.67, 1.685, p.y)) * smoothstep(1.56, 1.58, p.y);
	float stache = (1.0 - smoothstep(0.004, 0.007, abs(p.y - 1.616))) * (1.0 - smoothstep(0.024, 0.03, ax));
	float lips = (1.0 - smoothstep(0.005, 0.009, abs(p.y - 1.6))) * (1.0 - smoothstep(0.02, 0.026, ax));
	float front = smoothstep(0.0, 0.05, p.z);
	return clamp(max(max(lower * chin, side * smoothstep(-0.01, 0.03, p.z)), stache) - lips, 0.0, 1.0) * front;
}

void fragment() {
	int pt = int(part + 0.5);
	vec3 col = skin_c;
	float rough = 0.5;
	float spec = 0.35;
	bool skin = false;
	if (pt == 7) {
		vec4 h = texture(hair_tex, UV);
		if (h.a < 0.45) discard;
		col = hair_c * clamp(h.r / hair_avg, 0.35, 1.8);
		rough = 0.6;
		spec = 0.4;
	} else if (pt == 13) {
		vec4 h = texture(brow_tex, UV);
		if (h.a < 0.4) discard;
		col = hair_c * 0.75;
		rough = 0.8;
	} else if (pt == 15) {
		vec4 h = texture(lash_tex, UV);
		if (h.a < 0.4) discard;
		col = vec3(0.03, 0.025, 0.02);
	} else if (pt == 14) {
		col = texture(eye_tex, UV).rgb;
		rough = 0.22;
		spec = 0.4;
	} else if (pt == 6) {
		float d = texture(boot_tex, UV).r;
		col = boots_c * (0.55 + 0.9 * d);
		if (rp.y < 0.012) col = mix(col, vec3(0.85), 0.35);
		rough = 0.3;
		spec = 0.6;
	} else {
		float armw = wc.g;
		float headw = wc.b;
		vec3 sk = skin_c * mix(vec3(1.0), clamp(texture(skin_tex, UV).rgb / skin_avg, vec3(0.3), vec3(1.6)), 0.7);
		col = sk;
		skin = true;
		if (armw > 0.5) {
			float se = mix(SLEEVE, HAND + 0.03, long_sleeves);
			if (rp.y > se + 0.018 || (long_sleeves > 0.5 && rp.y > se)) {
				col = shirt_a * (0.95 + 0.05 * vnoise(rp.xy * 300.0));
				rough = 0.7; skin = false;
			} else if (rp.y > se) {
				col = trim; rough = 0.6; skin = false;
			} else if (rp.y < HAND && keeper > 0.5) {
				col = gloves_c; rough = 0.7; skin = false;
			}
		} else if (headw > 0.5) {
			float b = beard_mask(rp);
			float grain = 0.6 + 0.4 * hash2(floor(rp.xy * 3000.0));
			col = mix(col, hair_c * 1.1, b * clamp(beard, 0.0, 1.0) * 0.75 * grain);
			rough = mix(rough, 0.8, b * beard);
		} else {
			float back = clamp(-rp.z / 0.09, 0.0, 1.0);
			float nr = length(vec2(rp.x, rp.z - 0.005));
			float collar = mix(1.45, 1.52, back);
			if (nr < 0.106 && rp.y > collar + 0.03 || nr < 0.094 && rp.y > collar) {
			} else if (nr < 0.106 && rp.y > collar - 0.012) {
				col = trim; rough = 0.6; skin = false;
			} else if (rp.y > WAIST) {
				col = shirt_col(kuv);
				vec2 nm = number_mask(kuv);
				col = mix(col, num_o, nm.y);
				col = mix(col, num_c, nm.x);
				col = chest_marks(kuv, col);
				col *= fabric(kuv, clamp(fwidth(kuv.x) * 300.0, 0.0, 1.0));
				rough = 0.72; skin = false;
			} else if (rp.y > HEM) {
				col = shorts_c * (0.86 + 0.14 * smoothstep(0.71, 0.8, rp.y)) * (1.0 - 0.1 * smoothstep(0.4, 0.9, vnoise(rp.xy * vec2(60.0, 20.0))));
				rough = 0.66; skin = false;
			} else if (rp.y > BAND) {
			} else if (rp.y > SOCK) {
				col = band_c; rough = 0.8; skin = false;
			} else {
				col = socks_c * (0.92 + 0.08 * sin(rp.y * 480.0));
				rough = 0.85; skin = false;
			}
		}
	}
	if (skin) {
		BACKLIGHT = skin_c * vec3(0.5, 0.25, 0.18);
		// 3.3: ten daha mat (plastik parlaması yok), hafif kırmızımsı deri altı tonu
		spec = 0.22;
		rough = max(rough, 0.64);
		col *= vec3(1.0, 0.97, 0.95);
	} else if (pt != 6 && pt != 14) {
		// 3.3: kumaş boya doygunluğu (saf ekran rengi değil)
		col = mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, 0.88);
	}
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	col *= roof_tint(roof_shadow(wpos));
	ALBEDO = col;
	ROUGHNESS = mix(rough, rough * 0.55, wet);
	SPECULAR = spec;
	RIM = (skin ? 0.1 : 0.25) + glow * 0.5;
	RIM_TINT = 0.55;
	EMISSION = col * glow * 0.18;
}
