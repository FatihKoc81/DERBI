shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://shaders/pitch_common.gdshaderinc"
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float L; vec4 na; vec4 nb;
	ALBEDO = cim_rengi(wp.xz, L, na, nb);
}
