shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

uniform float wave_time = 0.0;
uniform float sky_height = 2.4;
uniform float crater_relief : hint_range(0.0, 1.0) = 0.8;

float crater_height(vec2 point, vec2 center, float size, float depth) {
	float r = length(point - center) / size;
	float bowl = 1.0 - smoothstep(0.0, 1.0, r);
	float rim = smoothstep(0.65, 0.92, r) * (1.0 - smoothstep(0.92, 1.2, r));
	return depth * (0.25 * rim - bowl);
}

float moon_height(vec2 point) {
	return crater_height(point, vec2(-0.15, 0.12), 0.14, 0.022)
		+ crater_height(point, vec2(0.12, -0.13), 0.17, 0.026)
		+ crater_height(point, vec2(0.22, 0.19), 0.075, 0.013)
		+ crater_height(point, vec2(-0.25, -0.18), 0.08, 0.013)
		+ crater_height(point, vec2(0.01, 0.27), 0.06, 0.009);
}

void fragment() {
	vec2 p = vec2(UV.x * 60.0, UV.y * sky_height);
	vec2 moon_offset = p - vec2(42.0, 0.95);
	float radius = length(moon_offset);
	float moon = 1.0 - smoothstep(0.49, 0.54, radius);
	vec3 sky = mix(vec3(0.025, 0.045, 0.10), vec3(0.08, 0.15, 0.22), UV.y);
	sky += vec3(0.13, 0.18, 0.23) * exp(-radius * 2.0);
	if (moon > 0.0) {
		float step_size = 0.008;
		float dx = (moon_height(moon_offset + vec2(step_size, 0.0)) - moon_height(moon_offset - vec2(step_size, 0.0))) / (2.0 * step_size);
		float dy = (moon_height(moon_offset + vec2(0.0, step_size)) - moon_height(moon_offset - vec2(0.0, step_size))) / (2.0 * step_size);
		vec2 sphere_xy = moon_offset / 0.52;
		vec3 normal = normalize(vec3(sphere_xy - crater_relief * vec2(dx, dy), sqrt(max(0.02, 1.0 - dot(sphere_xy, sphere_xy)))));
		vec3 light_direction = normalize(vec3(-0.45, -0.55, 1.0));
		float light = 0.55 + 0.45 * max(dot(normal, light_direction), 0.0);
		sky = mix(sky, vec3(0.78, 0.85, 0.88) * light, moon);
	}
	float x = p.x - wave_time * 0.13;
	float cloud = sin(x * 0.46 + sin(p.y * 3.0)) + 0.45 * sin(x * 1.1 - p.y * 4.0);
	float cover = smoothstep(0.4, 1.2, cloud) * 0.65;
	ALBEDO = mix(sky, vec3(0.13, 0.18, 0.23), cover);
}
