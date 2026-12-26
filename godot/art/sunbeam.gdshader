shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

void fragment() {
	float across = pow(max(0.0, 1.0 - abs(UV.x * 2.0 - 1.0)), 1.8);
	float depth_fade = pow(1.0 - UV.y, 1.4);
	float shimmer = 0.75 + 0.25 * sin(TIME * 0.8 + UV.y * 6.0);
	ALBEDO = vec3(0.18, 0.42, 0.39);
	ALPHA = 0.4 * across * depth_fade * shimmer;
}
