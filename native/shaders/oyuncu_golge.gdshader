shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// Oyuncunun yere düşen tek, net gölgesi (3.34): gövdenin ağı ışık yönünde yere yatırılır; üst üste gelen parçalar iki kez
// kararmasın diye saydam değil, sahanın kendi rengi koyulaştırılarak çizilir. Gölge haritası gerekmez.
#include "res://shaders/pitch_common.gdshaderinc"
global uniform vec4 sun_g;
uniform float koyuluk = 0.5;
uniform float boy = 1.0;                                  // gece projektör ışığı tepeden gelir: kısa ve açık gölge
void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	w.xz -= sun_g.xz / max(sun_g.y, 0.25) * max(w.y, 0.0) * boy;
	w.y = 0.012;
	wp = w.xyz;
	vec4 v = VIEW_MATRIX * w;
	v.xyz *= 1.0 - 0.06 / max(length(v.xyz), 1.0);       // çimle titremesin: göze 6 cm yakın
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	float L; vec4 na; vec4 nb;
	ALBEDO = cim_rengi(wp.xz, L, na, nb) * vec3(koyuluk, koyuluk * 1.04, koyuluk * 1.02);
}
