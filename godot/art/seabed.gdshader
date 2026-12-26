shader_type spatial;

uniform sampler2D sand_detail : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 world_position;
#include "res://art/underwater_lighting.gdshaderinc"

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float noise(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float grains = noise(floor(UV * vec2(1700.0, 180.0)));
	float ripple = sin(UV.x * 500.0 + sin(UV.y * 40.0) * 2.0);
	float sediment = sin(UV.y * 65.0 + sin(UV.x * 22.0));
	float sand = texture(sand_detail, UV * vec2(12.0, 2.0)).r;
	ALBEDO = mix(vec3(0.10, 0.18, 0.18), vec3(0.32, 0.37, 0.29), clamp(grains * 0.35 + sand * 0.35 + ripple * 0.1 + sediment * 0.08 + 0.15, 0.0, 1.0));
	NORMAL = relief_normal(NORMAL, VERTEX, sand, 0.05);
	EMISSION = vec3(0.17, 0.35, 0.28) * underwater_caustics(world_position, TIME) * 0.5;
	ROUGHNESS = 0.95;
}
