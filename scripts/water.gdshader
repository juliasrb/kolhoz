shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.18, 0.62, 0.74, 0.36);
uniform vec4 deep_color : source_color = vec4(0.08, 0.38, 0.58, 0.48);
uniform float wave_speed : hint_range(0.1, 4.0) = 1.35;
uniform float wave_height : hint_range(0.0, 0.08) = 0.018;

void vertex() {
	float w1 = sin(VERTEX.x * 1.9 + TIME * wave_speed) * cos(VERTEX.z * 1.7 + TIME * wave_speed * 0.85);
	float w2 = sin((VERTEX.x + VERTEX.z) * 3.1 - TIME * wave_speed * 1.3) * 0.5;
	VERTEX.y += (w1 + w2) * wave_height;

	float dx = cos(VERTEX.x * 1.9 + TIME * wave_speed) * 1.9 * wave_height;
	float dz = -sin(VERTEX.z * 1.7 + TIME * wave_speed * 0.85) * 1.7 * wave_height;
	NORMAL = normalize(vec3(-dx, 1.0, -dz));
}

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, fresnel * 0.75);
	// Subtle sun shimmer ripples
	float ripple = sin(UV.x * 42.0 + TIME * 2.1) * cos(UV.y * 42.0 - TIME * 1.7);
	col += vec3(0.04, 0.06, 0.07) * max(ripple, 0.0);

	ALBEDO = col;
	ROUGHNESS = 0.07;
	METALLIC = 0.08;
	SPECULAR = 0.75;
	ALPHA = clamp(mix(shallow_color.a, deep_color.a, fresnel), 0.30, 0.58);
}
