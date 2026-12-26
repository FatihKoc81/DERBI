shader_type spatial;
render_mode cull_back;
// 3.32 Yakın çekim kafası: 15 ayrı kafa ağı, ortak açılım (yuz_a/yuz_b). CUSTOM0 = ortak kafadaki konum (dudak, kaş, sakal çizgisi bütün yüzlerde aynı).
// Ten: gözenek ve kırışık kabartması, kan rengi, ışığın ten altında yayılması (light), iki katlı parlama. Göz: iris tel tel, kornea ışığı.
#define OWN_VERTEX
#define NEAR
#include "res://shaders/player_common.gdshaderinc"
uniform sampler2D yuz_a : source_color, filter_linear_mipmap, repeat_disable;     // 3.39 RGB: açık ten (CC0 fotoğraf, ortalamaya bölünmüş), A dudak
uniform sampler2D yuz_d : source_color, filter_linear_mipmap, repeat_disable;     // RGB: koyu ten, A kabartma
uniform sampler2D yuz_b : filter_linear_mipmap, repeat_disable;     // R sakal bölgesi, G saç dibi telleri
uniform sampler2D kil_tex : filter_linear_mipmap, repeat_enable;    // döşenen kıl: R sıra, G ton, B kirli sakal
uniform sampler2D kas_tex : filter_linear_mipmap, repeat_disable;   // dört kaş biçimi
uniform vec4 kas_sec = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 sakal = vec4(0.0, 0.0, 0.35, 0.0);        // yoğunluk, biçim (0 tam, 1 top sakal, 2 ince çerçeve, 3 bıyık), kirli sakal, boş
uniform vec3 iris_c = vec3(0.16, 0.07, 0.03);
uniform float solma = 0.0;
uniform vec4 ayar = vec4(1.25, 1.35, 1.08, 0.60);        // ten fotoğrafı: karşıtlık, doygunluk, parlaklık; kaşın dolgunluk eşiği
uniform float cil = 0.0;
uniform float ben = 0.0;
uniform float yas = 0.5;                                 // 0 genç, 1 olgun: kırışık ve kabartma
varying float mode;      // 1 ten, 2 göz, 0 diğer
varying float k_rough;
varying float k_spec;
varying float ten_k;      // 1 yüz, 0 yaka hizası (gövde gölgelendiricisiyle aynı ışık)

void vertex() {
	part = COLOR.r * 16.0;
	wc = COLOR;
	rp = CUSTOM0.xyz;
	ao = CUSTOM0.w;
	if (part > 10.5 && part < 12.5) VERTEX -= head_b * vec3(0.0, 0.0, mix(0.022, 0.0015, smoothstep(0.05, 0.4, face_e.y)));      // ağız kapalıyken diş görünmez
	if (abs(part - 11.0) < 0.5) VERTEX += head_b * (vec3(0.0, -0.0175, -0.006) * face_e.y);
	if (face_e != vec4(0.0) && part < 6.5) { VERTEX += head_b * face_ofs(rp, (transpose(head_b) * NORMAL).y); }
}

void fragment() {
	int pt = int(part + 0.5);
	vec3 col;
	float rough = 0.5;
	float spec = 0.35;
	float aok = ao;
	vec3 nn = NORMAL;
	mode = 0.0;
	ten_k = 1.0;
	float ax = abs(rp.x);
	float lumk = dot(skin_c, vec3(0.3, 0.59, 0.11));
	float acik = smoothstep(0.05, 0.36, lumk);                     // 0 koyu ten, 1 açık ten
	float px = fwidth(rp.y) + 1e-5;
	float near_k = 1.0 - smoothstep(0.0012, 0.004, px);
	if (pt == 14) {
		mode = 2.0;
		vec2 c = UV.x < 0.5 ? vec2(0.2905, 0.7075) : vec2(0.7085, 0.2965);
		vec2 q = (UV - c) / 0.1165;
		float r = length(q);
		float a = atan(q.y, q.x);
		float fib = vnoise(vec2(a * 14.0, r * 2.5)) * 0.6 + vnoise(vec2(a * 31.0 + 7.0, r * 5.0)) * 0.4;
		vec3 ir = iris_c * mix(0.55, 1.55, fib) * mix(1.25, 0.75, smoothstep(0.35, 1.0, r));
		ir = mix(ir, iris_c * vec3(1.5, 1.05, 0.6), (1.0 - smoothstep(0.42, 0.62, r)) * 0.45);
		ir *= 1.0 - 0.8 * smoothstep(0.80, 0.98, r);
		ir = mix(vec3(0.004), ir, smoothstep(0.36, 0.42, r));
		vec3 scl = texture(eye_tex, UV).rgb;
		scl = mix(vec3(0.62, 0.575, 0.545), scl, 0.4);
		scl = mix(scl, scl * vec3(1.0, 0.72, 0.66), smoothstep(1.7, 2.35, r) * 0.6);
		col = mix(ir, scl, smoothstep(0.95, 1.06, r));
		col *= mix(1.0, 0.92, smoothstep(0.95, 1.06, r));      // 3.33: göz akı parlak değil, faltaşı bakış olmasın
		// üst kapağın ve kirpiğin göze düşen gölgesi
		col *= mix(0.30, 1.0, smoothstep(1.6925, 1.6835, rp.y)) * mix(0.75, 1.0, smoothstep(0.0165, 0.024, ax) * smoothstep(0.0475, 0.040, ax));
		rough = 0.08;
		spec = 0.5;
		aok = 1.0;
	} else if (pt == 11 || pt == 12) {
		// dişler: aralarında ince koyu çizgi, kenarlara doğru gölgede
		float dk = abs(fract(UV.x * 11.0) - 0.5) * 2.0;
		col = vec3(0.80, 0.75, 0.67) * mix(1.0, 0.6, smoothstep(0.86, 0.99, dk)) * mix(1.0, 0.10, smoothstep(0.18, 0.5, abs(UV.x - 0.5)));
		col *= pt == 12 ? mix(1.0, 0.35, UV.y) : mix(0.4, 0.8, UV.y);
		rough = 0.3;
		aok = 0.8;
	} else if (pt == 15) {
		vec4 h = texture(lash_tex, UV);
		if (h.a < (rp.y < 1.6805 ? 0.86 : 0.45)) discard;
		col = mix(vec3(0.012, 0.009, 0.008), skin_c * 0.2, rp.y < 1.6805 ? 0.6 : 0.0);
		rough = 0.8;
		spec = 0.1;
	} else {
		mode = 1.0;
		vec4 a = texture(yuz_a, UV);
		vec4 dk = texture(yuz_d, UV);
		vec4 b = texture(yuz_b, UV);
		float kab = dk.a;
		vec3 ton = mix(dk.rgb, a.rgb, smoothstep(0.0, 0.75, acik)) * 2.0;
		ton = pow(max(ton, vec3(0.01)), vec3(ayar.x));
		ton = max(mix(vec3(dot(ton, vec3(0.3, 0.59, 0.11))), ton, ayar.y), vec3(0.02)) * ayar.z;
		col = skin_c * mix(vec3(1.0), ton, mix(0.85, 1.0, acik));
		// çil, ben
		if (cil > 0.0) {
			float f = smoothstep(0.66, 0.8, vnoise(rp.xy * 980.0)) * exp(-pow((ax - 0.03) / 0.035, 2.0) - pow((rp.y - 1.655) / 0.02, 2.0)) * smoothstep(0.1, 0.13, rp.z);
			col *= mix(vec3(1.0), vec3(0.86, 0.74, 0.66), f * cil * near_k);
		}
		if (ben > 0.0) {
			vec2 bp = vec2(fract(ben * 7.31) * 0.08 - 0.04, 1.60 + fract(ben * 3.77) * 0.075);
			col *= mix(vec3(1.0), vec3(0.36, 0.25, 0.2), 1.0 - smoothstep(0.0008, 0.0015, length(rp.xy - bp)));
		}
		// sakal: bölgeye göre sıklaşan ince teller; altındaki deri gölgelenir
		float reg = b.r;
		vec2 ku = UV * 16.0;
		float byk = smoothstep(1.608, 1.613, rp.y) * smoothstep(0.040, 0.034, ax) * step(0.11, rp.z);
		ku = mix(ku, vec2(ku.x * 0.62 - sign(rp.x) * ku.y * 0.78, sign(rp.x) * ku.x * 0.78 + ku.y * 0.62), step(0.5, byk));      // bıyık telleri yana taranır
		vec3 kl = texture(kil_tex, ku).rgb;
		float st = sakal.z * reg;
		col = mix(col, col * mix(vec3(0.82, 0.82, 0.84), vec3(0.74, 0.78, 0.83), acik), st * 0.7);
		col = mix(col, hair_c * 0.6 + skin_c * 0.12, smoothstep(1.02 - st * 0.75, 1.12 - st * 0.75, kl.b) * st * mix(0.25, 0.65, near_k));
		float d = reg * sakal.x;
		if (sakal.y > 2.5) d *= smoothstep(1.6125, 1.6145, rp.y) * smoothstep(0.036, 0.031, ax) * step(0.11, rp.z);
		else if (sakal.y > 1.5) d *= max(smoothstep(0.030, 0.014, distance(vec2(max(ax - 0.0, 0.0) * 0.55, rp.y), vec2(0.0, 1.556 + ax * 0.45)) * 1.0), smoothstep(1.612, 1.6145, rp.y) * smoothstep(0.036, 0.031, ax) * step(0.11, rp.z));
		else if (sakal.y > 0.5) d *= smoothstep(0.041, 0.031, ax + max(0.0, 1.585 - rp.y) * 0.45) * smoothstep(0.07, 0.10, rp.z);
		d *= mix(1.0, smoothstep(1.553, 1.561, rp.y + smoothstep(0.13, 0.10, rp.z) * 0.004), step(0.5, sakal.y));
		vec3 kc0 = hair_c * mix(1.0, 0.8, acik) + vec3(0.012, 0.009, 0.007);
		col = mix(col, col * 0.45 + kc0 * 0.25, smoothstep(0.05, 0.9, d) * mix(1.0, 0.75, near_k));
		float cov = smoothstep(1.0 - d * 1.05, 1.16 - d * 1.05, kl.r);
		col = mix(col, kc0 * mix(0.55, 1.45, kl.g), cov * mix(0.55, 0.95, near_k) * smoothstep(0.02, 0.2, d));
		// saç dibi
		float sc = scalp_mask(rp) * stubble * mix(1.0, smoothstep(1.632, 1.722, rp.y), solma);
		sc *= mix(0.55, 1.0, smoothstep(0.099, 0.084, rp.z) + smoothstep(1.71, 1.74, rp.y));
		sc *= 1.0 - 0.75 * smoothstep(0.074, 0.098, rp.z + 0.006 * (b.g - 0.5)) * smoothstep(0.040, 0.058, ax) * (1.0 - smoothstep(1.718, 1.745, rp.y));      // şakakta seyrelir
		float sd = sc * (0.75 + 0.25 * b.g);
		col = mix(col, hair_c * 0.5 + skin_c * 0.05, smoothstep(0.15, 1.0, sc) * 0.86 * mix(1.0, mix(smoothstep(0.25, 0.75, b.g), 1.0, smoothstep(0.35, 0.95, sc)), smoothstep(0.5, 0.75, stubble)));      // 3.38: saç çizgisi tel tel seyrelir
		col = mix(col, hair_c * 0.8, smoothstep(1.0 - sc, 1.12 - sc, b.g) * sc * 0.85 * smoothstep(0.35, 0.75, stubble));
		// kaş
		vec2 kq = vec2((ax - 0.006) / 0.060, ((1.716 - rp.y) / 0.036 - 0.55) * 1.15 + 0.55);      // 3.38: kaş inceldi
		kq.y -= 0.075 * (1.0 - smoothstep(0.0, 0.62, kq.x)) - 0.03;      // iç uç aşağı: üzgün değil, kararlı bakış
		float ks = dot(texture(kas_tex, clamp(kq, vec2(0.0), vec2(1.0))), kas_sec) * step(0.08, rp.z);
		vec3 kc = hair_c * 0.6 + skin_c * 0.03;
		col = mix(col, col * 0.62 + kc * 0.2, smoothstep(0.0, 0.5, textureLod(kas_tex, clamp(kq, vec2(0.0), vec2(1.0)), 4.0).r * 0.0 + dot(textureLod(kas_tex, clamp(kq, vec2(0.0), vec2(1.0)), 4.0), kas_sec) * step(0.08, rp.z)) * 0.8);
		col = mix(col, kc, smoothstep(0.03, ayar.w, ks) * 0.92);
		// ağız içi: dudakların arkasındaki yüz (ağ üretilirken işaretlenir)
		// ağız açılınca köşelerde gerilen dudak arası kesilir: arkasındaki dişler ve ağız içi görünür
		float ara = abs(rp.y - (1.6106 - 3.0 * ax * ax));
		float acikk = smoothstep(0.08, 0.35, face_e.y) * step(0.1, rp.z) * (1.0 - smoothstep(0.024, 0.029, ax));
		if (ara < 0.0021 && acikk > 0.6 && ax < 0.0205 && wc.a < 0.45) discard;
		col = mix(col, vec3(0.11, 0.026, 0.024), (1.0 - smoothstep(0.0018, 0.0032, ara)) * acikk);
		if (wc.a > 0.45) {
			col = vec3(0.11, 0.026, 0.024);
			aok = 1.0;
			mode = 0.0;
		}
		// kabartma: gözenek, kırışık, dudak çatlağı, kıl
		if (near_k > 0.01) {
			vec2 tp = vec2(1.0 / 2048.0, 0.0);
			float h0 = kab;
			float hx = texture(yuz_d, UV + tp.xy).a;
			float hy = texture(yuz_d, UV + tp.yx).a;
			nn = bump(nn, VERTEX, UV * 2048.0, vec2(hx - h0, hy - h0) * mix(0.0005, 0.0009, yas) * near_k);
		}
		float tz = exp(-pow(ax / 0.03, 2.0)) * smoothstep(0.12, 0.15, rp.z) * smoothstep(1.62, 1.635, rp.y);       // alın-burun hattı daha yağlı
		rough = mix(0.62, 0.50, tz) - (kab - 0.5) * 0.35;
		rough = mix(rough, 0.52, a.a);
		rough = mix(rough, 0.72, clamp(d + sc + smoothstep(0.1, 0.6, ks), 0.0, 1.0));
		spec = mix(0.27, 0.36, acik) * mix(0.55, 1.3, smoothstep(0.30, 0.62, kab)) * mix(1.0, 0.45, clamp(d + sc, 0.0, 1.0)) * mix(1.0, 0.8, a.a);
		// boyunda gövde derisine geçiş (yaka altında dikiş görünmesin)
		vec3 bx = skin_c * mix(vec3(1.0), clamp(texture(skin_tex, UV2).rgb / skin_avg, vec3(0.2), vec3(1.6)), vec3(0.8, 0.62, 0.6));
		ten_k = smoothstep(0.02, 0.45, wc.b);
		col = mix(bx, col, ten_k);
		rough = mix(0.6, rough, ten_k);
		spec *= mix(0.12, 1.0, smoothstep(0.0008, 0.0032, abs(rp.y - (1.6106 - 3.0 * ax * ax)) + smoothstep(0.030, 0.038, ax)));      // dudak arası parlamaz
		spec = mix(mix(0.15, 0.3, smoothstep(0.03, 0.3, lumk)), spec, ten_k);
		col *= mix(0.95, 0.74, smoothstep(0.02, 0.35, lumk));
	}
	if (mode < 0.5 && pt == 0) { spec = 0.0; rough = 1.0; }
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	aok = clamp(aok, 0.0, 1.0);
	col *= roof_tint_p(roof_shadow(wpos));
	if (mode > 0.5 && mode < 1.5) col *= pow(vec3(mix(0.46, 1.0, aok)), vec3(0.75, 1.1, 1.2));      // kapanan yerde ten kızıla döner, griye değil
	else col *= mix(0.7, 1.0, aok);
	NORMAL = nn;
	ALBEDO = col;
	AO = aok;
	AO_LIGHT_AFFECT = 0.2;
	k_rough = clamp(mix(rough, rough * 0.6, wet), 0.05, 1.0);
	ROUGHNESS = k_rough;
	SPECULAR = spec;
	k_spec = spec;
	float parla = pt == 14 ? smoothstep(0.982, 0.992, dot(NORMAL, normalize(vec3(-0.26, 0.36, 0.9)))) * 0.55 : 0.0;       // gözde canlılık veren ışık noktası
	EMISSION = col * glow * 0.30 + vec3(parla);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float nl = clamp(ndl, 0.0, 1.0);
	vec3 at = vec3(ATTENUATION);
	if (mode > 0.5 && mode < 1.5) {
		vec3 w = vec3(0.19, 0.10, 0.07) * ten_k;
		vec3 dif = clamp((vec3(ndl) + w) / (1.0 + w), 0.0, 1.0);
		at = pow(max(at, vec3(1e-4)), vec3(0.72, 1.0, 1.06));
		DIFFUSE_LIGHT += dif * at * LIGHT_COLOR / PI;
		// arkadan gelen ışık ve kenar ışığı: gövde derisiyle aynı (boyunda ton farkı olmaz)
		DIFFUSE_LIGHT += (vec3(1.0) - dif) / PI * skin_c * vec3(0.24, 0.09, 0.055) * mix(1.0, 0.6, ten_k) * ATTENUATION * LIGHT_COLOR;
		float kn = pow(max(1.0 - max(dot(NORMAL, VIEW), 0.0), 1e-4), (1.0 - k_rough) * 16.0);
		DIFFUSE_LIGHT += kn * (0.06 + glow * 0.5) * mix(vec3(1.0), skin_c, 0.6) * LIGHT_COLOR;
	} else {
		DIFFUSE_LIGHT += nl * at * LIGHT_COLOR / PI;
	}
	vec3 h = normalize(VIEW + LIGHT);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float nv = clamp(dot(NORMAL, VIEW), 0.05, 1.0);
	float vh = clamp(dot(VIEW, h), 0.0, 1.0);
	float s = 0.0;
	for (int i = 0; i < 2; i++) {
		float a = i == 0 ? k_rough * k_rough : k_rough * k_rough * 0.35;
		float a2 = a * a;
		float d = nh * nh * (a2 - 1.0) + 1.0;
		float D = a2 / (PI * d * d + 1e-6);
		float k = a * 0.5;
		s += (i == 0 ? 0.88 : 0.12) * D / (4.0 * (nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
	}
	float f0 = k_spec * k_spec * 0.16;
	float F = f0 + (1.0 - f0) * pow(1.0 - vh, 5.0) * clamp(k_spec * k_spec * 14.0, 0.0, 1.0);
	SPECULAR_LIGHT += vec3(min(s, 40.0) * F * nl * SPECULAR_AMOUNT) * LIGHT_COLOR * ATTENUATION;
}
