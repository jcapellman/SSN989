shader_type spatial;

// High-detail hull finish: welded plates with rivet rows, anechoic tiles,
// antifouling below the waterline, and wear. Used only in High detail mode.
uniform vec4 paint : source_color;
uniform vec4 antifoul : source_color = vec4(0.2, 0.07, 0.05, 1.0);
uniform float weathering = 0.2;
uniform float tiles = 0.0;
uniform float planar = 0.0;
uniform float hull_radius = 1.0;
uniform float waterline = 0.0;
uniform sampler2D steel_detail : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 world_position;
varying vec3 model_position;
#include "res://art/underwater_lighting.gdshaderinc"

void vertex() {
	model_position = VERTEX;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 surface = planar > 0.5 ? vec2(UV.x * 13.0, UV.y * 1.6) : vec2(UV.y * 9.2, UV.x * 6.2832 * hull_radius);
	float height = 0.0;
	float tone = 1.0;
	float rough = 0.62;
	float metal = 0.32;
	if (tiles > 0.5) {
		vec2 grid = surface / vec2(0.22, 0.16);
		vec2 cell = floor(grid);
		vec2 local = fract(grid);
		float grout = step(local.x, 0.07) + step(local.y, 0.09);
		tone = 0.82 + hash(cell) * 0.3;
		height = (1.0 - min(grout, 1.0)) * 0.8 + value_noise(surface * 30.0) * 0.15;
		tone *= 1.0 - min(grout, 1.0) * 0.55;
		rough = 0.92;
		metal = 0.02;
	} else {
		vec2 grid = surface / vec2(1.1, 0.55);
		vec2 cell = floor(grid);
		vec2 local = fract(grid);
		float seam = max(step(0.965, local.x), step(0.955, local.y));
		float rivet_row = step(0.9, local.y) + step(local.y, 0.05);
		float rivet = rivet_row * step(0.55, fract(surface.x * 14.0)) * step(fract(surface.x * 14.0), 0.8);
		tone = 0.9 + hash(cell) * 0.22 - seam * 0.22 + rivet * 0.1;
		height = 1.0 - seam * 0.8 + rivet * 0.5 + value_noise(surface * 18.0) * 0.12;
	}
	float plate = texture(steel_detail, surface * 0.35).r;
	float grime = value_noise(surface * 5.0 + 11.0);
	vec3 color = paint.rgb * (0.62 + plate * 0.55) * tone;
	float rust = smoothstep(0.78, 0.95, grime) * weathering;
	color = mix(color, vec3(0.34, 0.19, 0.09), rust);
	float below = 1.0 - smoothstep(waterline - 0.04, waterline + 0.04, model_position.y);
	color = mix(color, antifoul.rgb * (0.7 + plate * 0.5), below * antifoul.a);
	ALBEDO = color;
	NORMAL = relief_normal(NORMAL, VERTEX, height * 0.8 + plate * 0.4, 0.09);
	EMISSION = vec3(0.16, 0.36, 0.32) * underwater_caustics(world_position, TIME) * 0.35;
	METALLIC = metal;
	ROUGHNESS = clamp(rough + grime * 0.12 + rust * 0.2, 0.0, 1.0);
	RIM = 0.25;
	RIM_TINT = 0.6;
}
