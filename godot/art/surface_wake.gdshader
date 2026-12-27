shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float wave_time = 0.0;

void fragment() {
	float drift = UV.x * 25.0 - wave_time * 3.0;
	float center = 0.43 + 0.07 * sin(drift);
	float streak = 1.0 - smoothstep(0.05, 0.3, abs(UV.y - center));
	float foam = 0.55 + 0.45 * sin(drift * 1.3 + sin(drift * 0.7));
	float fade = smoothstep(0.0, 0.12, UV.x) * (1.0 - smoothstep(0.25, 1.0, UV.x));
	ALBEDO = vec3(0.73, 0.89, 0.84);
	ALPHA = streak * foam * fade * 0.65;
}
