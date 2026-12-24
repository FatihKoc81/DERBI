shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Kuru saha: yalnız yayılan ışık (parlama hesabı yok)
#include "res://shaders/pitch_common.gdshaderinc"
void fragment() {
	float L; vec4 na; vec4 nb;
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	ALBEDO = cim_rengi(wp.xz, vw, L, na, nb) * roof_tint(roof_shadow(wp));
	ROUGHNESS = 1.0;
}
