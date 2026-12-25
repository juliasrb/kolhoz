shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float sway_strength : hint_range(0.0, 0.4) = 0.08;
uniform float sway_speed : hint_range(0.1, 4.0) = 1.65;
uniform bool anchor_bottom = true;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float weight = anchor_bottom ? clamp(1.0 - UV.y, 0.0, 1.0) : 0.45;
	float wave = sin(TIME * sway_speed + world_pos.x * 0.85 + world_pos.z * 0.65) * sway_strength * weight;
	VERTEX.x += wave;
	VERTEX.z += wave * 0.55;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV) * tint_color;
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.78;
	BACKLIGHT = vec3(0.28, 0.34, 0.16);
}
