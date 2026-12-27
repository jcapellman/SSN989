shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform float wave_time = 0.0;
varying float phase;

void vertex() {
	phase = MODEL_MATRIX[3].x * 1.7;
	VERTEX.x += UV.y * 0.75 * sin(phase + wave_time * 1.2);
}

void fragment() {
	float ripple = 0.08 * sin(phase + wave_time * 1.2 + UV.y * 5.0);
	float across = pow(max(0.0, 1.0 - abs(UV.x * 2.0 - 1.0 + ripple)), 1.8);
	float depth_fade = pow(1.0 - UV.y, 1.4);
	float shimmer = 0.75 + 0.25 * sin(wave_time * 1.2 + phase + UV.y * 6.0);
	ALBEDO = vec3(0.22, 0.35, 0.46);
	ALPHA = 0.4 * across * depth_fade * shimmer;
}
