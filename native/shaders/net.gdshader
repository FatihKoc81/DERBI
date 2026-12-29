shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;
// Kale ağı: ince ipli kare ilmek (12 cm), delikler tam saydam; gol olunca topun çarptığı yerde esneyip titreyen şişkinlik.
// İp kalınlığı pikselden inceyse en az bir piksel çizilip aynı oranda soluklaşır: uzakta kaybolmaz, titremez, levha gibi dolmaz.
uniform float cell = 0.2033;         // 3.34: 2.44 m / 12, 7.32 m / 36: yayın uzaklığında da seçilen iri ilmek
uniform float rope = 0.094;          // Yakın çekimde daha ince ilmekler, uzakta ortalama örtü.
uniform float goal_x = 0.0;          // kale çizgisi (ilmek buradan sayılır)
uniform vec4 tint : source_color = vec4(0.92, 0.94, 0.97, 0.9);
uniform float light_k = 1.0;             // akşam/gece direklerden parlak durmasın
uniform vec3 hit_pos = vec3(0.0, -50.0, 0.0);
uniform float hit_amp = 0.0;
uniform float side = 1.0;
varying vec2 g;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = abs(NORMAL);
	vec3 q = vec3(w.x - goal_x, w.yz) / cell;
	g = n.x > 0.5 ? q.zy : (n.y > 0.5 ? q.xz : q.xy);   // arka / üst / yan yüz kendi düzleminde
	vec3 d = w - hit_pos;
	// İpler dikmelerde sabit, üst yüz ortada hafif sarkar. Darbe yan ağlara yayılır.
	float depth = clamp(abs(w.x - goal_x) / 2.2, 0.0, 1.0);
	float free_y = 1.0 - pow(clamp(abs(w.z)/3.66, 0.0, 1.0), 2.0);
	VERTEX.y -= 0.108 * free_y * sin(depth * 3.14159) * (w.y / 2.44);
	float fixed_end = smoothstep(0.0, 0.36, depth) * smoothstep(0.0, 0.4, w.y);
	VERTEX.x += side * (exp(-dot(d, d) * 0.9) * hit_amp + 0.064 * free_y) * fixed_end;
}
void fragment() {
	vec2 dx = dFdx(g);
	vec2 dy = dFdy(g);
	vec2 px = max(sqrt(dx * dx + dy * dy), vec2(1e-5));   // bir pikselin ilmek cinsinden boyu
	vec2 w = clamp(px, vec2(rope), vec2(0.5));
	vec2 f = 0.5 - abs(fract(g) - 0.5);                   // en yakın ipin ortasına uzaklık
	vec2 l = 1.0 - smoothstep(max(w - px, vec2(0.0)) * 0.5, (w + px) * 0.5, f);
	l *= rope / w;
	l = mix(l, vec2(rope), clamp(px * 2.0 - 1.0, 0.0, 1.0));   // ilmek pikselden küçükse ortalama örtü
	ALBEDO = tint.rgb * 0.95 * light_k;
	ALPHA = (l.x + l.y - l.x * l.y) * tint.a;
}
