shader_type spatial;

uniform sampler2D water_detail : source_color, repeat_enable, filter_linear_mipmap;
uniform float wave_time = 0.0;
varying vec3 local_position;
#include "res://art/underwater_lighting.gdshaderinc"

void vertex() {
	local_position = VERTEX;
	VERTEX.y += 0.075 * sin(VERTEX.x * 1.7 + wave_time * 1.2) * sin(VERTEX.z * 1.1 + wave_time * 0.7);
}

void fragment() {
	float wave = sin(local_position.x * 1.8 + local_position.z * 1.3 + wave_time * 1.2);
	float crosswave = sin(local_position.x * 3.2 - local_position.z * 2.1 - wave_time * 0.8);
	float foam = smoothstep(1.25, 1.8, wave + crosswave);
	float mapped_ripple = texture(water_detail, local_position.xz * 0.35 + vec2(wave_time * 0.025, wave_time * 0.01)).r;
	NORMAL = relief_normal(NORMAL, VERTEX, mapped_ripple, 0.05);
	ALBEDO = mix(vec3(0.12, 0.35, 0.38), vec3(0.35, 0.61, 0.60), clamp(0.2 + 0.15 * wave + 0.2 * foam + 0.3 * mapped_ripple, 0.0, 1.0));
	float moon_glint = exp(-pow((local_position.x - 12.0) / 2.5, 2.0)) * smoothstep(0.25, 0.95, mapped_ripple);
	EMISSION = vec3(0.25, 0.35, 0.43) * moon_glint * 0.35;
	ROUGHNESS = 0.23 + 0.1 * (1.0 - foam);
	SPECULAR = 0.6;
}
