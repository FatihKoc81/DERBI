shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Seyirci kartı (0.55 x 1.15 m dörtgen, sahaya bakar): baş, gövde, kollar silüeti; tezahürat, zıplama ve Meksika dalgası.
// INSTANCE_CUSTOM: x ten, y rastgele evre, z tür (0 normal, ~0.5 atkı, ~1 bayrak sallar), w taraf (0 ev, 1 deplasman).
uniform float excite = 0.2;
uniform float wave = -10.0;             // dalga açısı (radyan); < -5 kapalı
uniform float side_boost = 0.0;         // >0 ev sahibi coşar, <0 deplasman coşar
uniform vec3 skin0 : source_color = vec3(0.93, 0.76, 0.62);
uniform vec3 skin1 : source_color = vec3(0.4, 0.27, 0.18);
uniform float light_k = 1.0;
varying vec3 tint;
varying vec3 skin;
varying float arms;
varying float scarf;
varying float rnd;
varying vec3 cwp;
#include "res://shaders/roof_shadow.gdshaderinc"

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
	skin = mix(skin0, skin1, c.x);
	rnd = c.y;
	float ph = c.y * 6.2831853;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	cwp = o + vec3(0.0, 0.9, 0.0);
	float ang = atan(o.z, o.x);
	float w = 0.0;
	if (wave > -5.0) {
		float da = mod(ang - wave + 3.14159265, 6.2831853) - 3.14159265;
		w = exp(-da * da * 22.0);
	}
	float team = c.w > 0.5 ? -1.0 : 1.0;
	float ex = clamp(excite + side_boost * team * 0.6, 0.0, 1.0);
	float party = smoothstep(0.5, 0.95, ex);
	float active = step(0.5 - ex * 0.45, fract(c.y * 7.31));
	float hop = max(0.0, sin(TIME * (5.0 + c.y * 3.0) + ph)) * party * active;
	VERTEX.y += hop * 0.24 + w * 0.42;
	VERTEX.x += sin(TIME * (1.3 + c.y) + ph) * 0.025;
	arms = clamp(max(party * active, w) + step(0.985, c.y) * 0.6, 0.0, 1.0);
	scarf = step(0.35, c.z) * step(c.z, 0.7);
}

float sd_rbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	// 3.2: kişi başına boy/en farkı, gövdede silindir, başta küre gölgesi; saç, şapka, yüz, yaka ve kol çizgisi
	float sw = 0.88 + 0.24 * fract(rnd * 5.31);
	float sh = 0.9 + 0.14 * fract(rnd * 9.17);
	vec2 m = vec2((UV.x - 0.5) * 0.55 / sw, (1.0 - UV.y) * 1.15 / sh);
	float sway = sin(TIME * 3.0 + rnd * 20.0) * 0.02 * arms;
	vec2 hc = vec2(sway * 0.5, 0.93);
	float head = length(m - hc) - 0.1;
	float bw = 0.165 - (0.62 - m.y) * 0.05;
	float body = sd_rbox(m - vec2(0.0, 0.4), vec2(bw, 0.36), 0.07);
	float neck = sd_rbox(m - vec2(sway * 0.25, 0.79), vec2(0.045, 0.05), 0.02);
	float d = min(min(head, body), neck);
	float arm = 10.0;
	if (arms > 0.5) {
		vec2 a1 = m - vec2(0.19 + sway, 0.9);
		vec2 a2 = m - vec2(-0.19 + sway, 0.9);
		arm = min(sd_rbox(a1, vec2(0.04, 0.2), 0.03), sd_rbox(a2, vec2(0.04, 0.2), 0.03));
		d = min(d, arm);
	}
	if (d > 0.0) discard;
	float r2 = fract(rnd * 13.0);
	float r3 = fract(rnd * 71.3);
	vec3 base = mix(vec3(dot(tint, vec3(0.33))), tint, 0.78) * (0.8 + 0.28 * fract(rnd * 31.7));
	vec3 col = base;
	float shade = 1.0;
	if (head < 0.0) {
		vec2 hp = (m - hc) / 0.1;
		float nz = sqrt(max(0.0, 1.0 - dot(hp, hp)));
		col = skin;
		// yüz: göz ve kaş gölgesi, burun altı, ağız
		float eyes = step(abs(abs(hp.x) - 0.36), 0.13) * step(abs(hp.y - 0.08), 0.07);
		col *= 1.0 - 0.45 * eyes - 0.2 * step(abs(hp.x), 0.22) * step(abs(hp.y + 0.42), 0.06);
		// saç (çoğu koyu, bazıları sarı/kızıl; birkaçı kel); r3>0.86 şapka (takım renginde)
		vec3 hair = r2 < 0.55 ? vec3(0.06, 0.045, 0.035) : (r2 < 0.8 ? vec3(0.22, 0.14, 0.08) : (r2 < 0.93 ? vec3(0.62, 0.48, 0.26) : vec3(0.45, 0.2, 0.08)));
		float hline = 0.32 + 0.25 * fract(rnd * 3.7) - 0.2 * step(0.5, abs(hp.x));
		if (r3 > 0.86) {
			if (hp.y > 0.22) { col = tint * 0.9; }
			if (hp.y > 0.1 && hp.y < 0.26 && abs(hp.x) < 0.9) { col = tint * 0.55; }
		} else if (r2 < 0.96 && hp.y > hline) {
			col = hair;
		}
		shade = 0.5 + 0.5 * nz - 0.12 * hp.x;
	} else if (neck < 0.0 && body >= 0.0 && arm >= 0.0) {
		col = skin * 0.72;
	} else if (arm < 0.0 && body >= 0.0) {
		col = m.y > 1.05 ? skin : base;
		shade = 0.85;
	} else {
		float nx = clamp(m.x / bw, -1.0, 1.0);
		shade = 0.55 + 0.45 * sqrt(1.0 - nx * nx) - 0.1 * nx;
		// kollar gövdenin yanında: iki koyu çizgi; omuz üstü aydınlık; yaka V
		shade *= 1.0 - 0.28 * smoothstep(0.08, 0.0, abs(abs(m.x) - bw * 0.72)) * step(m.y, 0.7) * (1.0 - arms);
		shade *= 1.0 + 0.12 * smoothstep(0.62, 0.74, m.y);
		if (m.y > 0.68 && abs(m.x) < 0.07 - (0.76 - m.y) * 0.6) { col = skin * 0.85; }
		// forma şeridi / iki renk (bazıları), atkı
		if (fract(rnd * 17.3) > 0.7 && abs(m.y - 0.5) < 0.05) { col = vec3(1.0) - base * 0.55; }
		if (scarf > 0.5 && abs(m.y - 0.66) < 0.035) { col = vec3(1.0) - tint * 0.6; }
	}
	// alt kısım öndeki koltukların gölgesinde
	shade *= mix(0.55, 1.0, smoothstep(0.08, 0.45, m.y));
	ALBEDO = col * shade * light_k * roof_tint(roof_shadow(cwp));
	ROUGHNESS = 0.95;
}
