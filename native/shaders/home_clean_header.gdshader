shader_type canvas_item;
render_mode unshaded;
// Original owner's home artwork includes decorative button frames/icons in the image.
// Replace ONLY those small top-band regions at draw time; do not edit or rescale the art.
// Interpolate existing clean sky just above/below the old controls, with soft borders.
const vec2 ART_SIZE = vec2(1870.0, 841.0);

float rounded_box_distance(vec2 p, vec2 center, vec2 half_size, float radius) {
	vec2 q = abs(p - center) - half_size + vec2(radius);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
}

void fragment() {
	vec4 original = texture(TEXTURE, UV);
	vec2 p = UV * ART_SIZE;
	// Left rounded frame, respecting the nearby hair silhouette outside its lower-right corner.
	float left_d = rounded_box_distance(p, vec2(327.0, 56.0), vec2(196.0, 47.0), 26.0);
	float left_mask = 1.0 - smoothstep(-3.0, 4.0, left_d);
	vec2 left_top_uv = vec2(p.x, 5.0) / ART_SIZE;
	vec2 left_bottom_uv = vec2(min(p.x, 507.0), 102.0) / ART_SIZE;
	vec4 left_sky = mix(texture(TEXTURE, left_top_uv), texture(TEXTURE, left_bottom_uv), clamp((p.y - 5.0) / 97.0, 0.0, 1.0));

	// Three adjacent upper-right frames form one continuous dark sky strip.
	// Feather ends and bottom edge before the player's hair starts.
	float right_mask = smoothstep(1099.0, 1110.0, p.x)
		* (1.0 - smoothstep(1796.0, 1810.0, p.x))
		* smoothstep(8.0, 17.0, p.y)
		* (1.0 - smoothstep(76.0, 83.0, p.y));
	vec4 right_sky = mix(texture(TEXTURE, vec2(p.x, 6.0) / ART_SIZE),
		texture(TEXTURE, vec2(p.x, 82.0) / ART_SIZE), clamp((p.y - 6.0) / 76.0, 0.0, 1.0));
	COLOR = mix(mix(original, left_sky, left_mask), right_sky, right_mask);
}
