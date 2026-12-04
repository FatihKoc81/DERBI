shader_type spatial;
render_mode cull_disabled;
// Tribün seyircisi: örnek başına renk ve tezahürat zıplaması.
uniform float excite = 0.2;
varying vec3 tint;
void vertex(){
	float ph = float(INSTANCE_ID) * 1.618;
	float hop = max(0.0, sin(TIME * (5.0 + fract(ph) * 3.0) + ph * 6.28));
	VERTEX.y += hop * (0.05 + excite * 0.35) * step(0.35, fract(ph * 3.7) + excite * 0.6);
	VERTEX.x += sin(TIME * 2.0 + ph) * 0.03;
	tint = COLOR.rgb;
}
void fragment(){
	ALBEDO = tint;
	ROUGHNESS = 0.9;
}
