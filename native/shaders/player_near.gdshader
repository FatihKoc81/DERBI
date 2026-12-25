shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
// Futbolcu, yakın çekim (ayrıntılı ağ): yüz biçimi/ifadesi, kaş ve kirpik kartları.
#define NEAR
#include "res://shaders/player_common.gdshaderinc"

void fragment() {
	int pt = int(part + 0.5);
	vec3 col = skin_c;
	float rough = 0.6;
	float spec = 0.3;
	float rim = 0.0;
	float aok = ao;
	bool skin = false;
	vec3 nn = NORMAL;
	float px = fwidth(rp.y) + 1e-5;                 // pikselin dinlenme uzayındaki boyu: uzakta ayrıntı kapanır
	float near_k = 1.0 - smoothstep(0.0016, 0.006, px);
	if (pt == 7) {
		col = hair_c;
	} else if (pt == 14) {
		col = texture(eye_tex, UV).rgb;
		col = mix(col, col * vec3(1.35, 1.6, 1.5), smoothstep(0.5, 0.2, col.r));     // iris telefonda simsiyah kalmasın
		// göz kapağının göze düşen gölgesi: bembeyaz, dışarı fırlamış göz olmasın
		col *= mix(0.45, 0.92, smoothstep(1.6935, 1.681, rp.y));
		rough = 0.12;
		spec = 0.55;
	} else if (pt == 6 && rp.y > shoe_top(rp)) {
		// bileğin üstünde krampon değil tozluk
		float rib = 0.5 + 0.5 * sin(atan(rp.z, abs(rp.x) - 0.15) * 46.0);
		col = socks_c * (1.0 - 0.2 * rib * near_k) * (0.93 + 0.07 * sin(rp.y * 150.0));
		col *= mix(0.55, 1.0, smoothstep(0.0, 0.012, rp.y - shoe_top(rp)));      // kramponun ağzındaki gölge
		rough = 0.85;
	} else if (pt == 6) {
		float d = texture(boot_tex, UV).r;
		col = boots_c * (0.55 + 0.9 * d);
		if (rp.y < 0.012) col = mix(col, vec3(0.75), 0.3);
		rough = 0.34;
		spec = 0.5;
	} else if (pt == 1 || pt == 2) {
		vec2 cuv;
		if (pt == 1) {
			col = mix(shirt_col(kit_uv(rp, kuv.y)), shirt_a, sleeve_k(rp, false, px));
			vec3 nm = number_mask(kuv);
			col = mix(col, num_o, nm.y);
			col = mix(col, num_c, max(nm.x, nm.z));
			col = chest_marks(kuv, col);
			float nr = length(vec2(rp.x * 0.95, rp.z - 0.018));
			float back = clamp(-(rp.z - 0.018) / 0.07, -1.0, 1.0);
			float cl = max((nr - 0.083) * 1.3, 1.497 + 0.03 * back - rp.y);
			if (cl < 0.019) { col = trim; aok *= mix(0.8, 1.0, step(0.0035, abs(cl - 0.017))); }
			if (rp.y < WAIST + 0.016) { aok *= mix(0.82, 1.0, step(0.002, abs(rp.y - WAIST - 0.0145))); }
			cuv = vec2(kuv.x * 2.0, rp.y * 1.7);
		} else {
			col = mix(shirt_col(kit_uv(rp, kuv.y)), shirt_a, sleeve_k(rp, true, px));
			if (rp.y < SLEEVE + 0.02) { col = trim; }
			cuv = vec2(atan(rp.z, abs(rp.x) - 0.19) * 0.32, rp.y * 2.3 + 0.37);
		}
		vec4 ct = texture(cloth_tex, cuv);
		float fk = 0.55 + 0.45 * smoothstep(1.32, 1.0, rp.y);
		nn = bump(nn, VERTEX, cuv, (ct.rg - 0.5) * 0.24 * fk);
		col *= 1.0 - (1.0 - ct.b) * 0.2 * fk;
		col *= 1.0 + (texture(cloth_tex, rp.xy * 34.0).a - 0.5) * 0.28 * near_k;
		rough = 0.78; spec = 0.22; rim = 0.12;
	} else if (pt == 3) {
		col = shorts_c;
		float sx = abs(rp.x);
		float stripe = 1.0 - smoothstep(0.016, 0.016 + px * 2.0, abs(rp.z - 0.012));
		if (sx > 0.12) col = mix(col, trim, stripe * step(0.13, sx) * 0.9);
		if (rp.y < HEM + 0.014) aok *= mix(0.8, 1.0, step(0.002, abs(rp.y - HEM - 0.0125)));
		vec2 cuv = vec2(atan(rp.z, sx - 0.1) * 0.32 + sign(rp.x) * 0.21, rp.y * 1.9);
		vec4 ct = texture(cloth_tex, cuv);
		nn = bump(nn, VERTEX, cuv, (ct.rg - 0.5) * 0.2);
		col *= 1.0 - (1.0 - ct.b) * 0.2;
		rough = 0.74; spec = 0.24; rim = 0.1;
	} else if (pt == 5) {
		col = (rp.y > 1.1 ? shirt_a : (rp.y > 0.8 ? shirt_a : shorts_c)) * 0.22;
		rough = 0.95; spec = 0.05;
	} else if (pt == 15) {
		vec4 h = texture(lash_tex, UV);
		if (h.a < 0.62) discard;
		col = vec3(0.05, 0.035, 0.028);
	} else {
		float armw = wc.g;
		float headw = wc.b;
		// yüz ve kol/bacak dokusunun ortalaması farklı: her bölge kendi ortalamasına bölünür (ten rengi skin_c'den gelir)
		vec3 tx = texture(skin_tex, UV).rgb / mix(skin_avg, skin_avg_face, smoothstep(0.3, 0.6, headw));
		col = skin_c * mix(vec3(1.0), clamp(tx, vec3(0.2), vec3(1.6)), vec3(0.8, 0.62, 0.6));
		skin = true;
		if (armw > 0.5) {
			if (long_sleeves > 0.5 && rp.y > HAND + 0.03) {
				col = rp.y < HAND + 0.05 ? trim : shirt_a;
				vec4 ct = texture(cloth_tex, vec2(atan(rp.z, abs(rp.x) - 0.21) * 0.32, rp.y * 3.0));
				col *= 0.62 + 0.38 * ct.b;
				rough = 0.78; spec = 0.22; skin = false;
			} else if (rp.y < HAND + 0.03 && keeper > 0.5) {
				col = gloves_c; rough = 0.7; skin = false;
			}
		} else if (headw > 0.3) {
			float grain = 0.55 + 0.9 * texture(cloth_tex, rp.xy * vec2(23.0, 29.0) + rp.z * 11.0).a;
			grain = mix(1.0, grain, near_k);
			// yanak, burun ve kulakta kan rengi; göz çukuru hafif koyu: düz tek renk yüz yerine canlı ten
			vec2 ck = vec2((abs(rp.x) - 0.045) / 0.02, (rp.y - 1.633) / 0.018);
			float flush = exp(-dot(ck, ck)) * smoothstep(0.08, 0.12, rp.z) + 0.8 * exp(-pow(rp.x / 0.014, 2.0) - pow((rp.y - 1.642) / 0.012, 2.0)) * smoothstep(0.14, 0.16, rp.z);
			col *= mix(vec3(1.0), vec3(1.06, 0.86, 0.84), flush * 0.55);
			vec2 so = vec2((abs(rp.x) - 0.03) / 0.022, (rp.y - 1.686) / 0.014);
			col *= 1.0 - 0.22 * exp(-dot(so, so)) * smoothstep(0.1, 0.12, rp.z);
			if (beard > 0.0) {
				float b = beard_mask(rp) * beard;
				float hs = texture(cloth_tex, rp.xy * vec2(37.0, 17.0) + rp.zz * vec2(29.0, 5.0)).a;      // kıl kıl: düz boya lekesi değil
				float cover = mix(b, smoothstep(0.62 - b * 0.5, 0.72 - b * 0.3, hs), near_k * 0.7);
				col = mix(col, hair_c * 0.95 + skin_c * 0.05, clamp(cover * smoothstep(0.02, 0.3, b), 0.0, 0.93));
				rough = mix(rough, 0.85, b);
			}
			// her yetişkinde hafif tıraş gölgesi
			col = mix(col, col * vec3(0.84, 0.86, 0.9), beard_mask(rp) * (1.0 - beard) * 0.55);
			float sc = scalp_mask(rp) * stubble;
			col = mix(col, hair_c * 0.8 + skin_c * 0.07, clamp(sc * (0.72 + 0.3 * grain), 0.0, 0.96));
			rough = mix(rough, 0.85, sc);
			// 3.31: ağız açıkken dudakların arkasındaki yüz: üstte dişler, altta karanlık ağız içi
			if (face_e.y > 0.02 && abs(rp.x) < 0.027 && abs(rp.y - mouth.x) < 0.024 && rp.z < mouth.y - 24.0 * rp.x * rp.x - 0.0045 && rp.z > 0.1) {
				float dy = mouth.x - 3.0 * rp.x * rp.x - rp.y;
				float tooth = smoothstep(0.0085, 0.0075, dy + 60.0 * rp.x * rp.x * 0.1) * smoothstep(0.021, 0.018, abs(rp.x));
				tooth *= 1.0 - 0.35 * smoothstep(0.38, 0.5, abs(fract(rp.x / 0.0075) - 0.5));
				col = mix(vec3(0.035, 0.008, 0.008), vec3(0.62, 0.59, 0.53), tooth);
				rough = 0.4; aok = 1.0;
			}
			// ter parlaması: alın, burun, elmacık
			rough -= 0.1 * (1.0 - sc) * smoothstep(0.1, 0.15, rp.z);
		} else if (rp.y > HEM - 0.2 && rp.y > BAND) {
		} else if (rp.y > SOCK) {
			col = band_c; rough = 0.8; skin = false;
		} else if (rp.y < shoe_top(rp) - 0.002) {
			col = boots_c * 0.9; rough = 0.34; skin = false;                      // kramponun içinde kalan ayak: dışarı taşarsa krampon renginde
		} else if (rp.y < 0.5) {
			// tozluk: boyuna fitil örgü, önde tekmelik kabarıklığı
			float rib = 0.5 + 0.5 * sin(atan(rp.z - 0.0, abs(rp.x) - 0.15) * 46.0);
			col = socks_c * (1.0 - 0.2 * rib * near_k) * (0.93 + 0.07 * sin(rp.y * 150.0));
			rough = 0.85; skin = false;
		}
		if (skin) {
			// gözenek ve kas/damar ayrıntısı: deri dokusunun parlaklığından kabartma (yalnız yakında)
			if (near_k > 0.01) {
				vec2 tp = vec2(1.0 / 1024.0);
				float h0 = tx.g;
				vec2 g = vec2(texture(skin_tex, UV + vec2(tp.x, 0.0)).g / skin_avg.g - h0, texture(skin_tex, UV + vec2(0.0, tp.y)).g / skin_avg.g - h0);
				nn = bump(nn, VERTEX, UV * 1024.0, g * -0.0011 * near_k);
			}
			spec = mix(0.15, 0.3, smoothstep(0.03, 0.3, dot(skin_c, vec3(0.3, 0.59, 0.11))));      // koyu tende boz parlama olmaz
			BACKLIGHT = skin_c * vec3(0.24, 0.09, 0.055);
			rim = 0.06;
		}
	}
	if (!skin && (pt < 6)) {
		col = mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, 0.86);
	}
	// 3.31: gerçekçi yansıtma düzeyi: ten ve kumaş gündüz güneşinde beyaza yanmaz
	col *= skin ? mix(0.95, 0.74, smoothstep(0.02, 0.35, dot(skin_c, vec3(0.3, 0.59, 0.11)))) : 0.88;
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// ortam kapanması: çene altı, koltuk altı, göz çukuru, paça içi; dolaylı ışığı tam, doğrudan ışığı kısmen kısar
	aok = clamp(aok, 0.0, 1.0);
	col *= roof_tint_p(roof_shadow(wpos)) * mix(0.7, 1.0, aok);
	NORMAL = nn;
	ALBEDO = col;
	AO = aok;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = mix(rough, rough * 0.55, wet);
	SPECULAR = spec;
	RIM = rim + glow * 0.5;
	RIM_TINT = 0.6;
	EMISSION = col * glow * 0.18;
}
