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
uniform sampler2D lash_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D eye_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D boot_tex : filter_linear_mipmap;
uniform sampler2D cloth_tex : filter_linear_mipmap, repeat_enable;   // RG: kıvrım eğimi, B: kıvrım gölgesi, A: örgü/gözenek
uniform sampler2D kumas_tex : filter_linear_mipmap, repeat_enable;   // 3.38 yerine göre kıvrımlar (tools/players/kumas.py): RG eğim, B gölge
uniform float kum_yon = 1.0;                                          // -1: kıvrımlar aynalı (oyuncudan oyuncuya değişir)
uniform sampler2D plate_tex : filter_linear_mipmap, repeat_disable;  // forma arkası: R dolgu, G kontur (numara), B isim
uniform vec4 plate = vec4(0.0);                                       // bu oyuncunun levhadaki yeri (u0, v0, du, dv); du=0: yok
uniform float stubble = 0.8;                                          // saç dibi / kazınmış kafa gölgesi
uniform float flutter = 0.0;                                          // koşuda kumaş dalgalanması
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
	o += vec3(0.0, -0.0136, 0.0022) * lid * face_e.x;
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

#ifndef OWN_VERTEX
void vertex() {
	part = COLOR.r * 16.0;
	wc = COLOR;
	rp = CUSTOM0.xyz;
	ao = CUSTOM0.w;
	kuv = vec2(fract(atan(rp.z - 0.025, rp.x) / 6.2831853 + 1.0), (rp.y - 0.98) / 0.54);
	if (part > 0.5 && part < 3.5 && flutter > 0.0) {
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

// Desenin açısı pikselde hesaplanır: köşede hesaplanınca yan dikişte (1 -> 0 dönüşü) üçgenler ters renkle noktalanırdı.
vec2 kit_uv(vec3 p, float v) { return vec2(fract(atan(p.z - 0.025, p.x) / 6.2831853 + 1.0), v); }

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

// 3.37: krampon ve kol dikişi ağın üçgenlerine göre değil, dinlenme konumuna göre ayrılır. Krampon ağı bileğin üstüne uzanır, tozluk
// yer yer içinden çıkardı (renkli lekeler); omuzda gövde/kol sınırı testere gibi görünürdü (çapraz kuşağın ucu).
float shoe_top(vec3 p) { return 0.098 + 0.022 * smoothstep(0.015, 0.07, p.z) + 0.01 * smoothstep(-0.03, -0.06, p.z); }

// 3.38 krampon ayrıntısı: açık taban, burunda dikiş, iki eğik yan çizgi (bizim işaretimiz), bağcıklar
vec3 krampon(vec3 p, vec3 c) {
	float acik = step(0.22, dot(boots_c, vec3(0.3, 0.59, 0.11)));
	vec3 vur = mix(vec3(0.82), vec3(0.035), acik);
	float sx = abs(p.x) - 0.115;
	float e = 0.0016;
	c = mix(c, vur * 0.9, 1.0 - smoothstep(0.013, 0.013 + e, p.y));                                       // taban
	float q = p.z - p.y * 0.55 - 0.018;
	float cz = smoothstep(0.0, e, q) * (1.0 - smoothstep(0.011, 0.011 + e, q)) + smoothstep(0.019, 0.019 + e, q) * (1.0 - smoothstep(0.030, 0.030 + e, q));
	c = mix(c, vur, cz * step(0.024, p.y) * step(p.y, 0.062));
	float bag = smoothstep(0.35, 0.6, abs(fract((p.z + p.y * 0.4) / 0.0135) - 0.5) * 2.0);
	c = mix(c, vur * 0.95, (1.0 - bag) * step(0.055, p.z) * step(p.z, 0.118) * step(0.058, p.y) * (1.0 - smoothstep(0.017, 0.019, abs(sx - 0.012))));
	return c;
}

// 0 gövde deseni, 1 düz kol
float sleeve_k(vec3 p, bool kol, float px) {
	float x = 0.156 + 0.03 * smoothstep(1.38, 1.47, p.y);
	float k = smoothstep(x - 0.0008 - px, x + 0.0008 + px, abs(p.x));
	return kol ? max(k, smoothstep(1.35, 1.33, p.y)) : k * smoothstep(1.355, 1.365, p.y);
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
	float side = smoothstep(0.045, 0.066, ax) * smoothstep(0.03, 0.06, p.z) * (1.0 - smoothstep(0.086, 0.100, p.z));   // favori
	line = mix(line, 1.656, side);
	float ear = smoothstep(0.0735, 0.0755, ax) * smoothstep(1.704, 1.698, p.y) * smoothstep(0.010, 0.016, p.z) * smoothstep(0.067, 0.060, p.z);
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

// 3.38 Kumaş: parçanın dinlenme konumundan doku yeri. xyz: uv ve parça ölçeği (çevre, boy/satır); w: 1 geçerli
vec3 kumas(vec3 p, int pt, vec3 n, vec3 v, float k, out float golge) {
	float u; float y; vec2 olc;
	if (pt == 1) { u = fract(atan(p.z - 0.025, p.x) / 6.2831853 + 1.0); y = clamp((1.52 - p.y) / 0.67, 0.003, 0.99) * 0.6; olc = vec2(0.95, 1.1167); }
	else if (pt == 2) { u = fract(atan(p.z + 0.008, (abs(p.x) - 0.182) * 1.0) / 6.2831853 + 1.0); y = 0.62 + clamp((1.46 - p.y) / 0.24, 0.02, 0.97) * 0.18; olc = vec2(0.40, 1.3333); }
	else { u = fract(atan(p.z - 0.01, abs(p.x) - 0.10) / 6.2831853 + 1.0); y = 0.82 + clamp((0.90 - p.y) / 0.31, 0.02, 0.97) * 0.18; olc = vec2(0.62, 1.7222); }
	float yon = kum_yon * (pt == 1 ? 1.0 : (p.x < 0.0 ? -1.0 : 1.0));
	if (pt == 1 && yon < 0.0) u = fract(0.5 - u + 1.0);
	vec2 uv = vec2(u, y);
	vec2 ux = dFdx(uv), uy = dFdy(uv);
	ux.x -= round(ux.x); uy.x -= round(uy.x);              // dikişte (1 -> 0) türev sıçramaz
	vec3 t = textureGrad(kumas_tex, uv, ux, uy).rgb;
	golge = 1.0 - (0.75 - t.b) * 1.3;
	vec2 g = (t.rg - 0.5) / 0.6 * olc * k;
	vec3 px = dFdx(v), py = dFdy(v);
	vec3 r1 = cross(py, n), r2 = cross(n, px);
	float det = dot(px, r1);
	return normalize(abs(det) * n - (r1 * dot(g, ux) + r2 * dot(g, uy)) * sign(det));
}
