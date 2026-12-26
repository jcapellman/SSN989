shader_type spatial;

float noise(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float grains = noise(floor(UV * vec2(1700.0, 180.0)));
	float ripple = sin(UV.x * 500.0 + sin(UV.y * 40.0) * 2.0);
	float sediment = sin(UV.y * 65.0 + sin(UV.x * 22.0));
	ALBEDO = mix(vec3(0.10, 0.18, 0.18), vec3(0.32, 0.37, 0.29), grains * 0.6 + ripple * 0.12 + sediment * 0.08 + 0.15);
	ROUGHNESS = 0.95;
}
