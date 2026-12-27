shader_type spatial;

// High-detail fittings: fine grain, edge-style wear and a soft rim light.
uniform vec4 paint : source_color;
uniform vec4 glow : source_color = vec4(0.0);
uniform sampler2D steel_detail : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 model_position;
varying vec3 world_position;
#include "res://art/underwater_lighting.gdshaderinc"

void vertex() {
	model_position = VERTEX;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void fragment() {
	float detail = texture(steel_detail, model_position.zy * 0.65).r;
	// Fade the grain out before its cells shrink below a pixel and turn into noise.
	float cell = length(fwidth(model_position)) * 90.0;
	float fine = mix(hash(floor(model_position * 90.0)), 0.5, smoothstep(0.2, 0.7, cell));
	float wear = smoothstep(0.85, 1.0, texture(steel_detail, model_position.xz * 1.9).r);
	ALBEDO = paint.rgb * (0.7 + detail * 0.5 + fine * 0.08) + wear * 0.06;
	NORMAL = relief_normal(NORMAL, VERTEX, detail + fine * 0.25, 0.06);
	EMISSION = glow.rgb + vec3(0.16, 0.36, 0.32) * underwater_caustics(world_position, TIME) * 0.35;
	METALLIC = 0.4 - wear * 0.1;
	ROUGHNESS = 0.55 + fine * 0.15;
	RIM = 0.2;
	RIM_TINT = 0.5;
}
