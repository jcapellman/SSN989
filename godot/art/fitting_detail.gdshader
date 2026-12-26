shader_type spatial;

uniform vec4 paint : source_color;
uniform vec4 glow : source_color = vec4(0.0);
uniform sampler2D steel_detail : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 model_position;

void vertex() {
	model_position = VERTEX;
}

void fragment() {
	float detail = texture(steel_detail, model_position.zy * 0.65).r;
	ALBEDO = paint.rgb * (0.82 + detail * 0.3);
	EMISSION = glow.rgb;
	METALLIC = 0.28;
	ROUGHNESS = 0.72;
}
