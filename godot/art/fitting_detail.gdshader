shader_type spatial;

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

void fragment() {
	float detail = texture(steel_detail, model_position.zy * 0.65).r;
	ALBEDO = paint.rgb * (0.72 + detail * 0.52);
	NORMAL = relief_normal(NORMAL, VERTEX, detail, 0.04);
	EMISSION = glow.rgb + vec3(0.16, 0.36, 0.32) * underwater_caustics(world_position, TIME) * 0.35;
	METALLIC = 0.28;
	ROUGHNESS = 0.72;
}
