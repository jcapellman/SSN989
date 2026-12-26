shader_type spatial;

uniform vec4 paint : source_color;
uniform float weathering = 0.2;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 panel = UV * vec2(12.0, 32.0);
	float seams = step(0.975, fract(panel.y)) + step(0.988, fract(panel.x));
	float speck = grain(floor(UV * vec2(256.0, 512.0)));
	float rust = step(0.96, speck) * weathering;
	ALBEDO = paint.rgb * (0.9 + speck * 0.12 - seams * 0.13);
	ALBEDO = mix(ALBEDO, vec3(0.34, 0.19, 0.09), rust);
	METALLIC = 0.3;
	ROUGHNESS = 0.65 + speck * 0.15;
}
