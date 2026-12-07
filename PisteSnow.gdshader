shader_type spatial;
render_mode diffuse_burley;

varying vec2 ground;
varying vec3 snow_color;

void vertex() {
	ground = VERTEX.xz;
	snow_color = COLOR.rgb;
}

void fragment() {
	float drift = sin(ground.y * 0.21 + sin(ground.x * 0.17)) * sin(ground.x * 0.43 + ground.y * 0.09);
	float phase = ground.x * 54.0 + 0.8 * sin(ground.y * 0.035);
	float resolved = 1.0 - smoothstep(0.45, 3.0, fwidth(phase));
	float grooming = resolved * cos(phase);
	ALBEDO = snow_color * vec3(0.71, 0.76, 0.80) * (0.965 + 0.032 * drift + 0.032 * grooming);
	SPECULAR = 0.12;
	ROUGHNESS = 0.85;
}
