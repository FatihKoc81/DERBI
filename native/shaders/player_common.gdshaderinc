// Futbolcu gölgelendiricilerinin ortak bölümü (player.gdshader: uzak, player_near.gdshader: yakın çekim)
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
uniform vec3 skin_avg = vec3(0.55, 0.31, 0.22);        // kol/bacak (doğrusal)
uniform vec3 skin_avg_face = vec3(0.54, 0.23, 0.16);
uniform sampler2D hair_tex : filter_linear_mipmap, repeat_disable;
uniform float hair_avg = 0.25;
uniform sampler2D brow_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D lash_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D eye_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D boot_tex : filter_linear_mipmap;
uniform sampler2D cloth_tex : filter_linear_mipmap, repeat_enable;   // RG: kıvrım eğimi, B: kıvrım gölgesi, A: örgü/gözenek
uniform sampler2D plate_tex : filter_linear_mipmap, repeat_disable;  // forma arkası: R dolgu, G kontur (numara), B isim
uniform vec4 plate = vec4(0.0);                                       // bu oyuncunun levhadaki yeri (u0, v0, du, dv); du=0: yok
uniform float stubble = 0.8;                                          // saç dibi / kazınmış kafa gölgesi
uniform float flutter = 0.0;                                          // koşuda kumaş dalgalanması
uniform vec4 face_a = vec4(0.0);                                      // çene, yanak, burun, kaş kemiği (normal boyunca, -1..1)
uniform vec4 face_b = vec4(0.0);                                      // çene ucu, dudak, elmacık, kulak
uniform vec4 face_e = vec4(0.0);                                      // göz kırpma, ağız açma, gülümseme, kaş çatma (yakın çekim)
uniform mat3 head_b = mat3(1.0);                                      // kafa kemiğinin dönüşü (yalnız yakın çekimde güncellenir)

const float WAIST = 0.865;
const float HEM = 0.605;
const float BAND = 0.48;
const float SOCK = 0.455;
const float SLEEVE = 1.235;
const float HAND = 0.925;

varying float part;
varying vec4 wc;
varying vec3 rp;
varying vec2 kuv;
varying float ao;
#include "res://shaders/roof_shadow.gdshaderinc"

uniform vec2 mouth = vec2(1.61, 0.157);                               // dudak çizgisi (y) ve dudak ucu (z), yüz varyantına göre

// ny: noktanın dinlenme normali (alt dudağın üst yüzü yukarı, üst dudağın altı aşağı bakar: çizgi üstünde ikisini ayırır)
vec3 face_ofs(vec3 p, float ny) {
	// 3.31 Yüz ifadesi (dinlenme uzayında ötelenme): göz kapağı, çene/ağız, gülümseme, kaş. Kafa kemiğiyle döndürülür.
	vec3 o = vec3(0.0);
	float ax = abs(p.x);
	float front = smoothstep(0.09, 0.12, p.z);
	// göz kapağı: göz merkezinin üstündeki deri aşağı, göz küresinin önünden
	vec2 e = vec2((ax - 0.0305) / 0.019, (p.y - 1.689) / 0.0085);
	float lid = exp(-dot(e, e)) * front;
	o += vec3(0.0, -0.0125, 0.0022) * lid * face_e.x;
	// ağız açma: alt dudak + çene aşağı ve geri; ağız köşesi yerinde kalır, ağız içi (dudakların arkası) kıpırdamaz
	float ly = mouth.x - 3.0 * ax * ax;
	float d = ly - p.y + ny * 0.0014;
	float inner = smoothstep(mouth.y - 24.0 * ax * ax - 0.005, mouth.y - 24.0 * ax * ax - 0.007, p.z) * step(ly - 0.018, p.y) * step(ax, 0.026);
	float jaw = smoothstep(-0.0004, 0.0004, d) * smoothstep(1.50, 1.56, p.y) * smoothstep(0.03, 0.10, p.z) * (1.0 - inner);
	jaw *= mix(1.0 - smoothstep(0.012, 0.027, ax), 1.0 - 0.3 * smoothstep(0.03, 0.06, ax), smoothstep(0.002, 0.022, d));
	o += vec3(0.0, -0.019, -0.006) * jaw * face_e.y;
	// gülümseme: ağız köşeleri yana-yukarı, yanak kabarır
	vec2 c = vec2((ax - 0.027) / 0.016, (p.y - ly) / 0.013);
	float cor = exp(-dot(c, c)) * front;
	o += vec3(sign(p.x) * 0.0055, 0.006, -0.001) * cor * face_e.z;
	vec2 ck = vec2((ax - 0.041) / 0.016, (p.y - 1.632) / 0.016);
	o += vec3(0.0, 0.002, 0.004) * exp(-dot(ck, ck)) * front * face_e.z;
	// kaş çatma / kaldırma
	vec2 b = vec2((ax - 0.022) / 0.022, (p.y - 1.698) / 0.012);
	o += vec3(-sign(p.x) * 0.0025, -0.004, 0.0) * exp(-dot(b, b)) * front * face_e.w;
	return o;
}

// 3.31: her oyuncunun yüzü farklı: aynı ağ, kişiye özgü kemik/hacim farkları (normal boyunca)
float face_shape(vec3 p) {
	float ax = abs(p.x);
	float front = smoothstep(0.02, 0.09, p.z);
	float d = 0.0;
	vec2 q = vec2((p.y - 1.592) / 0.026, (p.z - 0.075) / 0.04);
	d += face_a.x * 0.0065 * exp(-dot(q, q)) * smoothstep(0.03, 0.055, ax);               // çene köşesi
	q = vec2((ax - 0.05) / 0.02, (p.y - 1.625) / 0.022);
	d += face_a.y * 0.0055 * exp(-dot(q, q)) * front;                                      // yanak
	q = vec2(ax / 0.017, (p.y - 1.64) / 0.016);
	d += face_a.z * 0.0042 * exp(-dot(q, q)) * smoothstep(0.135, 0.155, p.z);              // burun
	q = vec2((ax - 0.026) / 0.026, (p.y - 1.704) / 0.012);
	d += face_a.w * 0.0035 * exp(-dot(q, q)) * front;                                      // kaş kemiği
	q = vec2(ax / 0.024, (p.y - 1.567) / 0.016);
	d += face_b.x * 0.006 * exp(-dot(q, q)) * front;                                       // çene ucu
	q = vec2(ax / 0.026, (p.y - 1.602) / 0.009);
	d += face_b.y * 0.0026 * exp(-dot(q, q)) * front;                                      // dudak
	q = vec2((ax - 0.052) / 0.016, (p.y - 1.655) / 0.013);
	d += face_b.z * 0.0045 * exp(-dot(q, q)) * front;                                      // elmacık
	return d;
}

#ifndef OWN_VERTEX
void vertex() {
	part = COLOR.r * 16.0;
	wc = COLOR;
	rp = CUSTOM0.xyz;
	ao = CUSTOM0.w;
	kuv = vec2(fract(atan(rp.z - 0.025, rp.x) / 6.2831853 + 1.0), (rp.y - 0.98) / 0.54);
	if (wc.b > 0.5 || part > 6.5) {
#ifdef NEAR
		VERTEX += NORMAL * face_shape(rp);
		if (face_e != vec4(0.0) && part < 6.5 || part > 12.5) { VERTEX += head_b * face_ofs(rp, (transpose(head_b) * NORMAL).y); }
#endif
	} else if (part > 0.5 && part < 3.5 && flutter > 0.0) {
		// koşarken etek, kol ağzı ve paça dalgalanır
		float hem = part < 1.5 ? smoothstep(1.2, 0.87, rp.y) : (part < 2.5 ? smoothstep(1.36, 1.24, rp.y) : smoothstep(0.82, 0.61, rp.y));
		float w = sin(TIME * 21.0 + rp.y * 26.0 + kuv.x * 19.0) * 0.6 + sin(TIME * 13.0 - rp.y * 17.0 + kuv.x * 31.0) * 0.4;
		VERTEX += NORMAL * (w * 0.011 + 0.004) * hem * flutter;
	}
}

#endif

float hash2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// 3.31: forma arkası (isim + numara) maç başında üretilen levhadan. x dolgu, y kontur, z isim
vec3 number_mask(vec2 uv) {
	if (plate.z <= 0.0) return vec3(0.0);
	vec2 q = vec2((0.75 - uv.x) * 1.17 / 0.40 + 0.5, (0.955 - uv.y) * 0.54 / 0.42);
	if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) return vec3(0.0);
	return texture(plate_tex, plate.xy + q * plate.zw).rgb;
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
	if (abs(q.x) > 0.06 && abs(hx + 0.085) > 0.04 || abs(y) > 0.06 || uv.x > 0.5) return col;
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

// Sakal / kirli sakal (dinlenme pozunda yüz koordinatları): kenarları yumuşak, yanakta seyrek, çenede sık
float beard_mask(vec3 p) {
	float ax = abs(p.x);
	float edge = mix(1.668, 1.612, smoothstep(0.045, 0.118, p.z));              // yanak çizgisi: favoriden ağız köşesine iner
	float m = 1.0 - smoothstep(edge - 0.014, edge + 0.006, p.y);
	m *= smoothstep(1.505, 1.55, p.y + p.z * 0.2);                            // boyun altı
	m *= smoothstep(-0.005, 0.03, p.z);
	float st = exp(-pow((p.y - 1.6165 + ax * ax * 9.0) / 0.0052, 2.0)) * (1.0 - smoothstep(0.020, 0.036, ax)) * smoothstep(0.1, 0.13, p.z) * (0.62 + 0.3 * smoothstep(0.002, 0.01, ax));
	float gap = exp(-pow((p.y - 1.6015) / 0.0085, 2.0)) * (1.0 - smoothstep(0.019, 0.03, ax)) * smoothstep(0.1, 0.13, p.z);
	float under = exp(-pow((p.y - 1.588) / 0.004, 2.0)) * smoothstep(0.004, 0.012, ax) * (1.0 - smoothstep(0.014, 0.026, ax)) * 0.6;
	float ear = smoothstep(0.0725, 0.0745, ax) * smoothstep(0.004, 0.012, p.z) * smoothstep(1.625, 1.635, p.y);
	return clamp(max(m, st) - gap - under, 0.0, 1.0) * (1.0 - ear);
}

// Saç dibi: saç ağının altındaki kafa derisi (saç çizgisi keskin kask kenarı gibi durmasın; kazıtılmış kafada kısa saç)
float scalp_mask(vec3 p) {
	float ax = abs(p.x);
	float line = mix(1.612, 1.733 + 0.013 * smoothstep(0.018, 0.05, ax), smoothstep(0.035, 0.112, p.z)) + 0.002 * sin(p.x * 210.0 + 0.7) * smoothstep(0.08, 0.12, p.z);
	float side = smoothstep(0.045, 0.066, ax) * smoothstep(0.03, 0.06, p.z) * (1.0 - smoothstep(0.088, 0.098, p.z));   // favori
	line = mix(line, 1.652, side);
	float ear = smoothstep(0.0735, 0.0755, ax) * smoothstep(1.708, 1.702, p.y) * smoothstep(0.008, 0.016, p.z) * smoothstep(0.08, 0.072, p.z);
	return smoothstep(line - 0.006, line + 0.014, p.y) * (1.0 - ear);
}

// Işık gradyanından normal bozma (teğet verisi gerekmez): g = yüksekliğin uv eğimi
vec3 bump(vec3 n, vec3 v, vec2 uv, vec2 g) {
	vec3 px = dFdx(v), py = dFdy(v);
	vec2 ux = dFdx(uv), uy = dFdy(uv);
	vec3 r1 = cross(py, n), r2 = cross(n, px);
	float det = dot(px, r1);
	vec3 s = (r1 * dot(g, ux) + r2 * dot(g, uy)) * sign(det);
	return normalize(abs(det) * n - s);
}
