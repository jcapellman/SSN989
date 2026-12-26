float underwater_caustics(vec3 world_pos, float clock) {
	vec2 p = world_pos.xz * 0.75 + vec2(world_pos.y * 0.08, 0.0);
	float a = sin(p.x * 2.4 + sin(p.y * 1.8 + clock * 0.5) + clock * 0.8);
	float b = sin(p.y * 2.2 - sin(p.x * 1.5 - clock * 0.4) - clock * 0.65);
	float depth_fade = clamp((world_pos.y + 16.0) / 22.0, 0.22, 1.0);
	return pow(max(0.0, 1.0 - abs(a + b)), 8.0) * depth_fade;
}

vec3 relief_normal(vec3 normal, vec3 position, float height, float strength) {
	vec3 dx = dFdx(position);
	vec3 dy = dFdy(position);
	vec3 r1 = cross(dy, normal);
	vec3 r2 = cross(normal, dx);
	float determinant = dot(dx, r1);
	vec3 gradient = sign(determinant) * (dFdx(height) * r1 + dFdy(height) * r2);
	return normalize(max(abs(determinant), 0.000001) * normal - strength * gradient);
}
