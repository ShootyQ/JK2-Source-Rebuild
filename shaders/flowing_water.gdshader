shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// Animated flowing water shader (works on Compatibility & Forward+ renderers)
uniform vec4 shallow_color : source_color = vec4(0.10, 0.36, 0.44, 0.82);
uniform vec4 deep_color : source_color = vec4(0.03, 0.12, 0.20, 0.94);
uniform vec4 foam_color : source_color = vec4(0.78, 0.90, 0.96, 1.0);
uniform vec2 flow_direction = vec2(0.0, 1.0);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.75;
uniform float wave_scale : hint_range(1.0, 30.0) = 8.0;
uniform float wave_height : hint_range(0.0, 0.25) = 0.04;
uniform float foam_threshold : hint_range(0.3, 0.95) = 0.72;
uniform float roughness_val : hint_range(0.02, 0.5) = 0.08;

float wave_pattern(vec2 uv, float t) {
	vec2 dir = normalize(flow_direction + vec2(0.0001));
	vec2 p1 = uv * wave_scale - dir * t * flow_speed;
	vec2 p2 = uv * (wave_scale * 1.7) - dir * t * (flow_speed * 1.35) + vec2(3.1, 1.7);
	float w1 = sin(p1.x * 2.3 + cos(p1.y * 1.9)) * 0.5 + 0.5;
	float w2 = sin(p2.y * 2.7 - sin(p2.x * 2.1)) * 0.5 + 0.5;
	return mix(w1, w2, 0.45);
}

void vertex() {
	float w = wave_pattern(UV, TIME);
	VERTEX.y += (w - 0.5) * wave_height;
}

void fragment() {
	float w = wave_pattern(UV, TIME);
	float eps = 0.01;
	float wx = wave_pattern(UV + vec2(eps, 0.0), TIME);
	float wy = wave_pattern(UV + vec2(0.0, eps), TIME);

	// Procedural ripple normal
	vec3 ripple_n = normalize(vec3((w - wx) * 2.5, (w - wy) * 2.5, 1.0));
	NORMAL_MAP = ripple_n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.65;

	// Fresnel reflection tint
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 base_col = mix(deep_color.rgb, shallow_color.rgb, clamp(w * 0.7 + fresnel * 0.6, 0.0, 1.0));

	// Foam crests on faster-moving ridges
	float foam = smoothstep(foam_threshold, 1.0, w);
	ALBEDO = mix(base_col, foam_color.rgb, foam * 0.65);
	ALPHA = mix(shallow_color.a, 0.98, fresnel * 0.5 + foam * 0.4);
	METALLIC = 0.15;
	ROUGHNESS = mix(roughness_val, 0.45, foam);
}
