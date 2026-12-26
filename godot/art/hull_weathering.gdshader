shader_type spatial;

uniform vec4 paint : source_color;
uniform float weathering = 0.2;
uniform sampler2D steel_detail : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 world_position;
#include "res://art/underwater_lighting.gdshaderinc"

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 panel = UV * vec2(12.0, 32.0);
	float seams = step(0.975, fract(panel.y)) + step(0.988, fract(panel.x));
	float speck = grain(floor(UV * vec2(256.0, 512.0)));
	float rust = step(0.96, speck) * weathering;
	float plate = texture(steel_detail, UV * vec2(3.0, 5.0)).r;
	ALBEDO = paint.rgb * (0.65 + plate * 0.65 + speck * 0.12 - seams * 0.20);
	ALBEDO = mix(ALBEDO, vec3(0.34, 0.19, 0.09), rust);
	NORMAL = relief_normal(NORMAL, VERTEX, plate, 0.07);
	EMISSION = vec3(0.16, 0.36, 0.32) * underwater_caustics(world_position, TIME) * 0.35;
	METALLIC = 0.3;
	ROUGHNESS = 0.65 + speck * 0.15;
}
